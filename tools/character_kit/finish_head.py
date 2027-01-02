"""The last step for every built character. It works on the finished body.glb and changes nothing else in it:
1. sharper planes for the face, its expressions included      2. a closed skull under the hair
3. a second, cleaner set of normals that only light uses (kept where tangents go)      4. shade.png: the shadow of fringe and hood on the face
python finish_head.py <characters/name> [<where the unfinished body is kept>]
The unfinished body is kept, so this can be run again after changing a number. Per character: "planes" in character.json."""
import sys, os, json, struct, shutil
sys.path += [os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv')]
import cv2, numpy as np
# ---- taste, each a share of the distance from eye to chin unless noted
PLANES = dict(eyes_wide=1.10, eyes_tall=1.22,      # times as large
    nose=-.050, chin=.085, lips=.012, dent=.016,      # how far forward each comes
    cheek=.030, jaw=.085, hollow=.020, shorter=.045, chin_flat=.22,
    # for grown men, and anyone with stronger bones. All off unless asked for
    bridge=0., nose_down=0.,      # how far a straight nose stands out at its tip; how far the tip comes down
    jaw_corner=0., puff=0., brow_ridge=0.,      # how far the jaw drops below the ear; how much soft cheek goes; how far the brow stands out
    brow_down=0., brow_thick=1., eyes_tilt=0., lash=1., mouth_wide=1., iris=0.,
    brow_flat=0., lids=0., mouth_down=0., eyes_in=0., forehead=1., crease=0,
    hair_form=.07,      # how much each lock of hair is lit by its own round shape. Near 0 all hair is one smooth form (sculpted hair); .4 for hair built of big separate locks, or it goes flat
    head_size=1., head_down=0., head_back=0., face_depth=1.)      # head_back: metres the whole head moves back over the neck; face_depth: how deep the face is from ear to nose, times as much (hair stays, so the fringe hangs further over the brow), for a face that sticks out like a snout. head_size: the whole head with its hair, times as large, for a head too small for the body (adults here are 6.3 to 6.7 heads tall, hair included); head_down: metres it sinks toward the shoulders, for a neck too tall.
#           #      # eyes_in: how far the eyes move toward the nose (with smooth only); forehead: how tall the head is above the brows, times as much.
#           # crease: 1 draws the fold of the eyelid as one thin line, because the game turns its soft shadow into a dark lump. the resting mood. brow_flat: 0 keeps the slope, .4 is about level; lids: how far the eyes are closed at rest, .3 looks bored; mouth_down: corners of the mouth, .02 is a lot
#      # lash: times as thick. iris: times as large and round whatever the eye does; 0 lets it stretch along
# ready-made faces: "planes": {"like": "man"} in character.json starts from one, and anything else written there changes it
LIKE = {'young': {}, 'man': dict(smooth=.013, crease=1, eyes_wide=1.16, eyes_tall=1.22, eyes_tilt=.008, iris=1.20, lash=1.15, brow_down=0., brow_thick=1.12, nose_wide=.135,
        profile=[[.45, .02], [.2, .035], [.04, .0], [-.37, .134], [-.42, .140], [-.455, .112], [-.50, .050], [-.60, .046], [-.655, .036], [-.70, .038], [-.78, .022], [-.86, .026], [-.92, .012], [-.97, -.018], [-1.0, -.06]])}
# smooth: the face is stretched as smoothly as possible between its drawn edges, so it cannot get dents. The number is how wide a dent may be and still vanish, in metres.
# profile: the line down the middle seen from the side, as height (0 at the eyes, -1 at the chin) and how far forward, in eye-to-chin lengths
SKULL = dict(deep=2.02, tall=1.06, wide=.955)      # deep: front to back in eye-to-chin lengths; tall and wide: times the face's own forehead

WHERE = sys.argv[1].rstrip('/\\'); NAME = os.path.basename(WHERE); KEEP = sys.argv[2] if len(sys.argv) > 2 else os.path.dirname(os.path.abspath(__file__)) + f'/../../art/characters/{NAME}'
os.makedirs(KEEP, exist_ok=True); BUILT, BODY = KEEP + '/body_unfinished.glb', WHERE + '/body.glb'
def load(path): d = open(path, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]; return json.loads(d[20:20 + n]), bytearray(d[28 + n:])
j, blob = load(BODY)
if j['asset'].get('extras', {}).get('finished_head'): j, blob = load(BUILT)
else:
    import time
    for go in range(10):      # Windows sometimes holds a file for a moment, for instance while it is scanned
        try: shutil.copyfile(BODY, BUILT); break
        except OSError:
            if go == 9: raise
            time.sleep(1)
taste = dict(PLANES); own = {}
if os.path.exists(KEEP + '/character.json'): own = json.load(open(KEEP + '/character.json', encoding='utf-8')).get('planes', {})
elif os.path.exists(KEEP + '/planes.json'): own = json.load(open(KEEP + '/planes.json', encoding='utf-8'))
taste.update(LIKE[own.get('like', 'young')]); taste.update(own)
KIND = {5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}; WIDE = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}
def raw(view, kind, count, wide, offset=0): v = j['bufferViews'][view]; return np.frombuffer(bytes(blob), KIND[kind], count * wide, v.get('byteOffset', 0) + offset).reshape(-1, wide).copy()
def get(i):
    a = j['accessors'][i]; w = WIDE[a['type']]; out = raw(a['bufferView'], a['componentType'], a['count'], w, a.get('byteOffset', 0)) if 'bufferView' in a else np.zeros((a['count'], w), KIND[a['componentType']])
    if 'sparse' in a: s = a['sparse']; at = raw(s['indices']['bufferView'], s['indices']['componentType'], s['count'], 1, s['indices'].get('byteOffset', 0))[:, 0]; out[at] = raw(s['values']['bufferView'], a['componentType'], s['count'], w, s['values'].get('byteOffset', 0))
    return out
def put(values, kind=5126, shape='VEC3', target=34962):
    values = np.ascontiguousarray(values, KIND[kind]); blob.extend(b'\0' * (-len(blob) % 4)); j['bufferViews'].append(dict(buffer=0, byteOffset=len(blob), byteLength=values.nbytes, target=target)); blob.extend(values.tobytes())
    a = dict(bufferView=len(j['bufferViews']) - 1, componentType=kind, count=len(values), type=shape)
    if shape == 'VEC3': a.update(min=values.min(0).tolist(), max=values.max(0).tolist())
    j['accessors'].append(a); return len(j['accessors']) - 1
def save(path):
    blob.extend(b'\0' * (-len(blob) % 4)); j['buffers'][0]['byteLength'] = len(blob); text = json.dumps(j, separators=(',', ':')).encode(); text += b' ' * (-len(text) % 4)
    open(path, 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(text) + len(blob)) + struct.pack('<I4s', len(text), b'JSON') + text + struct.pack('<I4s', len(blob), b'BIN\0') + blob)
unit = lambda a: a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9); bell = lambda a, r: np.exp(-(a / r) ** 2)
def ease(a, b, v): t = np.clip((v - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
# ---- 0. hair that was sculpted as one piece with the clothes becomes a part of its own, found by its color ("hair_hue": lowest and highest, 0 to 180)
if 'hair_hue' in taste:
    paint = cv2.imread(KEEP + '/paint_unfinished.png' if os.path.exists(KEEP + '/paint_unfinished.png') else WHERE + '/paint.png')[..., :3]; hsv = cv2.cvtColor(paint, cv2.COLOR_BGR2HSV); H, Wd = paint.shape[:2]; lo, hi = taste['hair_hue']; is_hair = ((hsv[..., 0] >= lo) & (hsv[..., 0] <= hi) & (hsv[..., 1] > 95)).astype(np.float32); mask = np.zeros((H, Wd), np.uint8); k_hair = len(j['materials']); j['materials'].append(dict(name='Hair', doubleSided=True, pbrMetallicRoughness=dict(metallicFactor=0))); head = [j['nodes'][k]['name'] for k in j['skins'][0]['joints']].index('Head')
    for m in j['meshes']:
        for p in list(m['primitives']):
            if j['materials'][p['material']]['name'] != 'Paint': continue
            uv, tri = get(p['attributes']['TEXCOORD_0']).astype(float) * (Wd, H), get(p['indices']).reshape(-1, 3).astype(int); own = (get(p['attributes']['WEIGHTS_0']) * (get(p['attributes']['JOINTS_0']) == head)).sum(1); pos = get(p['attributes']['POSITION'])
            spots = [np.array(k) for k in ((.34, .33, .33), (.7, .15, .15), (.15, .7, .15), (.15, .15, .7))]; share = np.mean([is_hair[tuple(np.clip(np.einsum('k,ikj->ij', k, uv[tri])[:, ::-1].astype(int), 0, (H - 1, Wd - 1)).T)] for k in spots], 0); on = own[tri].min(1) > .3
            key = np.unique((pos / 2e-5).round().astype(np.int64), axis=0, return_inverse=True)[1].ravel()[tri]; n = key.max() + 1
            for _ in range(6): v = np.zeros(n); c = np.zeros(n); [(np.add.at(v, key[:, k], share), np.add.at(c, key[:, k], 1)) for k in range(3)]; share = .4 * share + .6 * (v / np.maximum(c, 1))[key].mean(1)      # neighbors agree, so the edge is clean
            if 'hair_from' in taste: pick = np.full(len(tri), m.get('name') in taste['hair_from'])      # meshes that are all hair, once the clothes are pieces of their own
            else: pick = on & (share > .5)
            print('LOOK hair found:', int(pick.sum()), 'of', len(tri), 'triangles')
            for which, material in ((pick, k_hair), (~pick, p['material'])):
                if not which.any(): continue
                t = tri[which]; used, new = np.unique(t, return_inverse=True); q = dict(attributes={}, indices=put(new.reshape(-1, 1), 5125, 'SCALAR', 34963), material=material)
                for name, a in p['attributes'].items(): A = j['accessors'][a]; q['attributes'][name] = put(get(a)[used], A['componentType'], A['type']); [j['accessors'][-1].update({w: A[w]}) for w in ('normalized',) if w in A]
                m['primitives'].append(q)
            m['primitives'].remove(p); [cv2.fillConvexPoly(mask, np.round(t).astype(np.int32), 255) for t in uv[tri[pick]]]
    # its picture: the sculpt's smudges calmed to one clean color with a little of the locks left in
    inside = mask > 0; f = paint.astype(np.float32); w = inside.astype(np.float32); wide = lambda a, s: cv2.GaussianBlur(a * (w[..., None] if a.ndim == 3 else w), (0, 0), s) / (np.maximum(cv2.GaussianBlur(w, (0, 0), s), 1e-3)[..., None] if a.ndim == 3 else np.maximum(cv2.GaussianBlur(w, (0, 0), s), 1e-3))
    light_ = f.max(2); base = np.percentile(f[inside & (light_ > np.median(light_[inside]))], 55, 0); base = base.max() - (base.max() - base) * 1.22; tone_ = np.clip(wide(light_, 2) / base.max(), .45, 1.2); tone_ = 1 + (tone_ - 1) * .62; tidy = np.clip(base * tone_[..., None], 0, 255)
    grow = cv2.dilate(mask, np.ones((25, 25))) > 0; out = np.where(grow[..., None], tidy, base); 
    if 'hair_color' in taste:      # [red, green, blue] of the hair in plain light; the eyebrows go along, a little darker
        aim = np.array(taste['hair_color'][::-1], float); out = np.clip(out * (aim / base), 0, 255); base = aim; brow = cv2.imread(WHERE + '/brow.png', -1); seen = brow[..., 3] > 200; brow[..., :3] = np.clip(brow[..., :3] * (aim * .78 / np.maximum(np.median(brow[seen][:, :3], 0), 1)), 0, 255); cv2.imwrite(WHERE + '/brow.png', brow)
    cv2.imwrite(WHERE + '/hair.png', out.astype('uint8')); print('LOOK hair color', base.round()[::-1])
parts = [(m, p, j['materials'][p['material']]['name']) for m in j['meshes'] for p in m['primitives']]; face = {n: p for _, p, n in parts if n.startswith('Face_')}
skin0 = get(face['Face_skin']['attributes']['POSITION']).astype(float); iris = get(face['Face_iris']['attributes']['POSITION']).astype(float)
EX, EY = np.abs(iris[:, 0]).mean(), (iris[:, 1].min() + iris[:, 1].max()) / 2; middle = skin0[np.abs(skin0[:, 0]) < .003]; CHIN = middle[:, 1].min(); D = EY - CHIN; EZ = np.median(middle[np.abs(middle[:, 1] - EY) < .1 * D][:, 2]); W = np.percentile(np.abs(skin0[(np.abs(skin0[:, 1] - EY) < .1 * D) & (skin0[:, 2] > EZ - .8 * D)][:, 0]), 97)
print('LOOK', NAME, 'eye', round(EY, 4), 'chin', round(CHIN, 4), 'between', round(D, 4), 'half width', round(W, 4))

# ---- 1. planes. v runs from 0 at the eyes to -1 at the chin, u from 0 in the middle to 1 at the side
def shaped(p):
    x, y, z = p.T.copy(); side = np.where(x < 0, -1., 1.); x = np.abs(x); u, v = x / W, (y - EY) / D; T = taste; front = ease(EZ - .75 * D, EZ - .35 * D, z)
    near = np.exp(-np.maximum(((x - EX) / (.25 * D)) ** 2 + ((y - EY) / (.21 * D)) ** 2 - .35, 0) * 1.6) * front; nx = EX + (x - EX) * (1 + (T['eyes_wide'] - 1) * near); ny = EY + (y - EY) * (1 + (T['eyes_tall'] - 1) * near)
    z += D * T['nose'] * bell(v + .42, .085) * bell(u, .13) * ease(EZ + .02 * D, EZ + .16 * D, z)
    z += D * front * (T['chin'] * bell(v + 1.0, .20) * bell(u, .34) + T['lips'] * bell(v + .66, .07) * bell(u, .20) - T['dent'] * bell(v + .81, .055) * bell(u, .20))
    z += D * front * T['cheek'] * bell(u - .56, .20) * bell(v + .30, .24)
    nx *= 1 + front * (T['jaw'] * bell(v + .80, .11) * ease(.12, .32, u) - T['hollow'] * bell(v + .52, .10) * ease(.45, .65, u) + T['chin_flat'] * bell(v + 1.0, .07) * (1 - ease(.12, .3, u)))
    ny += D * T['shorter'] * ease(-.42, -1.0, v); ny += D * T['eyes_tilt'] * near * np.clip((x - EX) / (.25 * D), -1, 1)
    if T['bridge']:      # a straight ridge from between the eyes to the tip, with flat sides
        down = np.clip((.06 - v) / .50, 0, 1); ridge = EZ + D * (-.005 + T['bridge'] * down); wide = .085 + .085 * down; tent = np.clip(1 - u / wide, 0, 1) ** .8 * ease(.20, .04, v) * ease(-.50, -.44, v); z += (ridge - z) * tent * (z > EZ - .1 * D)
        ny -= D * T['nose_down'] * bell(v + .44, .07) * bell(u, .20) * ease(EZ + .03 * D, EZ + .12 * D, z)
    z -= D * front * T['puff'] * bell(u - .58, .22) * bell(v + .62, .22); nx *= 1 - T['puff'] * .9 * bell(v + .55, .16) * ease(.35, .6, u) * front
    ny -= D * T['jaw_corner'] * ease(EZ - .12 * D, EZ - .62 * D, z) * ease(-.50, -.68, v)
    z += D * front * T['brow_ridge'] * bell(v - .20, .085) * ease(.80, .45, u); nx *= 1 + (T['mouth_wide'] - 1) * bell(v + .66, .09) * (1 - ease(.30, .5, u)) * front
    return np.stack([side * nx, ny, z], -1)
# the drawn outline: [height, half width] pairs seen from the front, both in eye-to-chin lengths, 0 at the eyes and -1 at the chin. The head is made to match it
_t = get(face['Face_skin']['indices']).reshape(-1, 3).astype(int); EDGES = np.unique(np.sort(np.concatenate([_t[:, [0, 1]], _t[:, [1, 2]], _t[:, [2, 0]]]), 1), axis=0); EDGES = EDGES[(skin0[EDGES][..., 2] > EZ - .62 * D).all(1)]      # the face without the ears
def widths(p, at):
    a, b = p[EDGES[:, 0]], p[EDGES[:, 1]]; ha, hb = (a[:, 1] - EY) / D, (b[:, 1] - EY) / D; out = []
    for v in at: s = (ha - v) * (hb - v) <= 0; t = ((v - ha) / np.where(np.abs(hb - ha) < 1e-9, 1, hb - ha))[s, None]; x = np.abs(a[s] + (b[s] - a[s]) * np.clip(t, 0, 1))[:, 0]; out.append(x.max() / D if len(x) else np.nan)
    return np.array(out)
if taste.get('smooth'):      # instead of all the planes above
    u_, first, weld = np.unique((skin0 / 2e-5).round().astype(np.int64), axis=0, return_index=True, return_inverse=True); weld = weld.ravel(); X0 = skin0[first]; T_ = weld[_t]; T_ = T_[(T_[:, 0] != T_[:, 1]) & (T_[:, 1] != T_[:, 2]) & (T_[:, 0] != T_[:, 2])]; n_ = len(X0)
    def eyes(p):      # only the eyes grow
        q = p.copy(); s_ = np.where(p[:, 0] < 0, -1., 1.); x = np.abs(p[:, 0]); near = np.exp(-np.maximum(((x - EX) / (.25 * D)) ** 2 + ((p[:, 1] - EY) / (.21 * D)) ** 2 - .35, 0) * 1.6) * ease(EZ - .75 * D, EZ - .35 * D, p[:, 2])
        q[:, 0] = s_ * (EX + (x - EX) * (1 + (taste['eyes_wide'] - 1) * near) - D * taste['eyes_in'] * near * np.clip(x / (.3 * EX), 0, 1)); q[:, 1] = EY + (p[:, 1] - EY) * (1 + (taste['eyes_tall'] - 1) * near) + D * taste['eyes_tilt'] * near * np.clip((x - EX) / (.25 * D), -1, 1); return q
    # the bend of the surface at every point, from the angles of its triangles
    La = np.zeros((n_, n_)); area = np.zeros(n_)
    for a, b, c in ((0, 1, 2), (1, 2, 0), (2, 0, 1)):
        i, k, o = T_[:, a], T_[:, b], T_[:, c]; e1, e2 = X0[i] - X0[o], X0[k] - X0[o]; cr = np.linalg.norm(np.cross(e1, e2), axis=1); w = np.clip((e1 * e2).sum(1) / np.maximum(cr, 1e-12), .05, 4) / 2; np.add.at(La, (i, k), w); np.add.at(La, (k, i), w); np.add.at(area, i, cr / 6)
    La -= np.diag(La.sum(1)); area = np.maximum(area, np.median(area) * .2); De = La / area[:, None]
    e_, c_ = np.unique(np.sort(np.concatenate([T_[:, [0, 1]], T_[:, [1, 2]], T_[:, [2, 0]]]), 1), axis=0, return_counts=True); rim = np.zeros(n_, bool); rim[e_[c_ == 1]] = True; near_rim = rim.copy(); inner = rim & (X0[:, 2] > EZ - .45 * D) & (X0[:, 1] < EY + .3 * D) & (X0[:, 1] > CHIN + .2 * D); ring = inner.copy()
    for _ in range(2): g = ring[e_].any(1); ring[e_[g]] = True      # the lids and lips keep their own shape
    v_, u_x = (X0[:, 1] - EY) / D, np.abs(X0[:, 0]) / D; ear = X0[:, 2] < EZ - .72 * D; mid_ = (np.abs(X0[:, 0]) < 8e-4) & (X0[:, 2] > EZ - .3 * D) & ~rim; line = np.array(sorted(taste['profile'])); flat = line[(line[:, 0] > 0) | (line[:, 0] <= -.5)]      # without the nose at first
    goal = eyes(X0); hold = np.ones(n_); reach = np.full(n_, float(taste['smooth'])); reach *= 1 - .25 * ease(-.55, -.80, v_)
    fixed = rim | ring | ear; hold[fixed] = 400; reach[fixed] = .0008; goal[mid_, 2] = EZ + D * np.interp(v_[mid_], *flat.T); on = mid_ & (v_ > -1.0) & (v_ < .4); hold[on] = 60
    lip = ring & (u_x < .30) & (v_ < -.5); goal[lip, 2] += np.interp(v_[lip], *flat.T) * D + EZ - np.interp(v_[lip], *(lambda m: (np.sort(v_[m]), X0[m][np.argsort(v_[m]), 2]))(mid_ & (v_ < -.45)))      # lips go along with the profile
    nose = (u_x < .30) & (v_ < -.02) & (v_ > -.56) & ~fixed & ~mid_; hold[nose] = .02
    A_ = (De * (area * reach ** 4)[:, None]).T @ De + np.diag(area * hold); X1 = np.linalg.solve(A_, (area * hold)[:, None] * goal)
    # the lips lie almost flat: in depth they mostly follow the smooth face, not the sculpt
    hz = hold.copy(); hz[lip] = 2; rz = reach.copy(); rz[lip] = taste['smooth'] * .6; X1[:, 2] = np.linalg.solve((De * (area * rz ** 4)[:, None]).T @ De + np.diag(area * hz), area * hz * goal[:, 2]); X1[X0[:, 0] == 0, 0] = 0
    # then the nose: one straight ridge with flat sides
    v1 = (X1[:, 1] - EY) / D; rise = np.maximum(np.interp(v1, *line.T) - np.interp(v1, *flat.T), 0); wide_ = D * taste['nose_wide'] * (.55 + .45 * np.clip(-v1 / .42, 0, 1)); t_ = np.abs(X1[:, 0]) / wide_; X1[:, 2] += D * rise * np.clip(1 - np.sqrt(t_ ** 2 + .045) + .212, 0, 1) * ~fixed
    base_, move_ = eyes(X0), X1 - eyes(X0)
    def shaped(p):
        q = eyes(p); out = q.copy()
        for i in range(0, len(p), 1500): d2 = ((p[i:i + 1500, None] - X0[None]) ** 2).sum(-1); w = 1 / (d2 + 1e-9) ** 2 * (d2 < d2.min(1, keepdims=True) * 4 + 2e-6); out[i:i + 1500] += (w @ move_) / w.sum(1, keepdims=True) * np.exp(-np.maximum(np.sqrt(d2.min(1)) - .012, 0) / .01)[:, None]
        u, v = np.abs(p[:, 0]) / D, (p[:, 1] - EY) / D; out[:, 1] -= D * taste['mouth_down'] * np.clip(u / .11, 0, 1.4) ** 2 * (1 - ease(.17, .32, u)) * np.exp(-((v + .667) / .07) ** 2) * ease(EZ - .5 * D, EZ - .2 * D, p[:, 2])
        return out
if taste.get('outline'):
    want = np.array(sorted(taste['outline'])); LEVELS = np.linspace(want[0, 0], want[-1, 0], 61); before = shaped; RATIO = np.ones(61); soft = np.exp(-(np.arange(-9, 10) / 3.5) ** 2 / 2); soft /= soft.sum(); smooth_ = lambda a: np.convolve(np.pad(a, 9, 'edge'), soft, 'valid'); aim = smooth_(np.interp(LEVELS, *want.T))
    def shaped(p):
        q = before(p); v = (q[:, 1] - EY) / D; k = np.interp(v, LEVELS, RATIO); u = np.abs(q[:, 0]) / W; q[:, 0] *= 1 + (k - 1) * ease(.0, .72, u + .5 * ease(-.75, -.95, v)) * ease(want[-1, 0] + .75, want[-1, 0] - .15, v) * np.maximum(ease(EZ - .95 * D, EZ - .66 * D, q[:, 2]), ease(-.48, -.66, v)); return q      # the ears stay where they are
    for _ in range(12): got = widths(shaped(skin0), LEVELS); got = np.where(np.isnan(got), aim / 1, got); RATIO = smooth_(RATIO * np.clip(aim / got, .85, 1.18))
if taste['forehead'] != 1:      # a lower head above the brows, all of it alike
    tall_ = shaped; LINE_ = EY + .235 * D
    def shaped(p): q = tall_(p); q[:, 1] = np.where(q[:, 1] > LINE_, LINE_ + (q[:, 1] - LINE_) * taste['forehead'], q[:, 1]); return q
if taste['crease'] and os.path.exists(WHERE + '/line.png'):
    pic = cv2.imread(WHERE + '/line.png', -1); h, w = pic.shape[:2]; rows = np.arange(h)[:, None] / h; a = pic[..., 3]; a[(rows < .215) | (rows < .25) & (a < 215)] = 0; fold = np.zeros((h * 4, w * 4), np.uint8); t = np.linspace(0, 1, 40)
    for side in (1, -1):
        x = .625 + t * .205; y = .150 - .055 * np.sin(np.pi * np.clip(t * .9 + .05, 0, 1)); x = x if side > 0 else 1 - x
        for i in range(39): cv2.line(fold, (int(x[i] * w * 4), int(y[i] * h * 4)), (int(x[i + 1] * w * 4), int(y[i + 1] * h * 4)), 255, int(6 + 8 * np.sin(np.pi * t[i])), cv2.LINE_AA)
    fold = cv2.resize(fold, (w, h), interpolation=cv2.INTER_AREA); dark = np.median(pic[a > 250][:, :3], 0); pic[..., :3] = np.where((rows < .25)[..., None], dark, pic[..., :3]); pic[..., 3] = np.maximum(a, fold); cv2.imwrite(WHERE + '/line.png', pic)
def tris(p): return get(p['indices']).reshape(-1, 3).astype(int)
def clean(P, N, T, reach):
    """Normals averaged over everything within reach, along the surface, so folds stay and facets go."""
    key = np.unique((P / 2e-5).round().astype(np.int64), axis=0, return_inverse=True)[1].ravel(); n = key.max() + 1; at = np.zeros((n, 3)); at[key] = P; E = np.unique(np.sort(np.concatenate([key[T[:, [0, 1]]], key[T[:, [1, 2]]], key[T[:, [2, 0]]]]), 1), axis=0); E = E[E[:, 0] != E[:, 1]]
    a = np.zeros((n, 3)); np.add.at(a, key, N); a = unit(a); long = np.linalg.norm(at[E[:, 0]] - at[E[:, 1]], axis=1); turns = int(np.clip((reach / max(np.median(long), 1e-4)) ** 2, 2, 40))
    for _ in range(turns):
        w = np.clip((a[E[:, 0]] * a[E[:, 1]]).sum(1) - .15, 0, 1)[:, None]; b = a.copy(); np.add.at(b, E[:, 0], a[E[:, 1]] * w); np.add.at(b, E[:, 1], a[E[:, 0]] * w); a = unit(b)
    return a[key]
def set_light(p, n): p['attributes']['TANGENT'] = put(np.concatenate([n, np.ones((len(n), 1))], 1), shape='VEC4')
for name, p in face.items():
    P = get(p['attributes']['POSITION']).astype(float); placed = shaped
    if name == 'Face_iris' and taste['iris']:
        def placed(q): s = np.sign(P[:, :1]); c = np.concatenate([s * EX, np.full_like(s, EY), np.full_like(s, P[:, 2].mean())], 1); r = shaped(c) + (q - c) * taste['iris']; r[:, 2] = q[:, 2]; return r
    if name == 'Face_line' and taste['lash'] != 1:      # the upper lashes grow upward from the lid
        def placed(q): r = shaped(q); base = EY + .055 * D; r[:, 1] += np.maximum(P[:, 1] - base, 0) * (taste['lash'] - 1); return r
    if name == 'Face_brow' and (taste['brow_down'] or taste['brow_flat'] or taste['brow_thick'] != 1):
        def placed(q):
            r = shaped(q); k = np.polyfit(np.abs(P[:, 0]), P[:, 1], 1); line = np.polyval(k, np.abs(P[:, 0])); r[:, 1] += (P[:, 1] - line) * (taste['brow_thick'] - 1) - D * taste['brow_down'] - (np.abs(P[:, 0]) - EX) * taste['brow_flat']; out = np.stack([r[:, 0], r[:, 1] * 0, r[:, 2] - EZ + .75 * D], 1); r += .035 * D * unit(out); return r
    looks = next((m['extras']['targetNames'] for m in j['meshes'] if p in m['primitives'] and 'targetNames' in m.get('extras', {})), []); less = 1.; start = P
    if taste['lids'] and 'blink' in looks and name not in ('Face_brow', 'Face_iris'): less = 1 - taste['lids']; start = P + taste['lids'] * get(p['targets'][looks.index('blink')]['POSITION'])      # part of the blink becomes the resting face
    Q = placed(start); p['attributes']['POSITION'] = put(Q)
    for i_, t in enumerate(p.get('targets', [])):
        by = get(t['POSITION']).astype(float); look = looks[i_] if looks else ''
        if look == 'blink': by *= less
        if look == 'smirk' and name == 'Face_skin' and taste.get('smooth'):      # both lips move together, or the line between them breaks
            m = (np.abs(P[:, 0]) < .0125) & (np.abs(P[:, 1] - EY + .667 * D) < .0012) & (P[:, 2] > P[:, 2].max() - .025); w = np.exp(-((P[m, 0][:, None] - P[m, 0][None]) / .0012) ** 2); fix = (w @ by[m]) / w.sum(1, keepdims=True) - by[m]; far = np.linalg.norm(P[:, None] - P[m][None], axis=-1); by += fix[far.argmin(1)] * np.exp(-(far.min(1) / .004) ** 2)[:, None]
        moved = placed(start + by) - Q; moved[:, 1] = np.where((name == 'Face_brow') & bool(taste['brow_ridge'] or taste.get('smooth')) & (moved[:, 1] < 0), moved[:, 1] * .55, moved[:, 1]); moved[np.abs(moved) < 1e-6] = 0; t['POSITION'] = put(moved)
    T = tris(p); n = np.zeros_like(Q); f = np.cross(Q[T[:, 1]] - Q[T[:, 0]], Q[T[:, 2]] - Q[T[:, 0]]); [np.add.at(n, T[:, k], f) for k in range(3)]; set_light(p, clean(Q, unit(n), T, .004))
levels = (0, -.25, -.5, -.65, -.8, -.9, -.96); across = widths(get(face['Face_skin']['attributes']['POSITION']).astype(float), levels); print('LOOK outline', dict(zip(levels, across.round(3).tolist())))
if across[4] > .56 * across[0] or across[5] > .45 * across[0]: print('LOOK WARNING: heavy jaw. Seen from the front the head will look like a pear. Give it an "outline"')
if (np.diff(across) > .004).any(): print('LOOK WARNING: the face gets wider again on the way down to the chin')
skin = get(face['Face_skin']['attributes']['POSITION']).astype(float); SKIN_T = tris(face['Face_skin'])

# the top edge of the neck goes up inside the head, or a slit opens under a narrower jaw
for m, p, n in parts:
    if n != 'NeckSkin' or not (taste.get('outline') or taste.get('smooth')): continue
    q = get(p['attributes']['POSITION']).astype(float); key = np.unique((q / 2e-5).round().astype(np.int64), axis=0, return_inverse=True)[1].ravel(); t = key[tris(p)]; e, c = np.unique(np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1), axis=0, return_counts=True); edge = e[c == 1]; loop = np.arange(key.max() + 1)
    for _ in range(400):      # which open edge each point belongs to
        low = np.minimum(loop[edge[:, 0]], loop[edge[:, 1]]); was = loop.copy(); np.minimum.at(loop, edge[:, 0], low); np.minimum.at(loop, edge[:, 1], low)
        if (was == loop).all(): break
    on = np.isin(key, edge); mine = loop[key]; top_loop = max(np.unique(mine[on]), key=lambda k: q[on & (mine == k)][:, 1].mean()); rim = on & (mine == top_loop) & (q[:, 1] > CHIN - .35 * D)
    q[rim, 1] += .24 * D; q[rim, 0] *= .86; p['attributes']['POSITION'] = put(q)

# what lies on the face, such as an eyepatch, goes forward with it
for m, p, n in parts:
    if n.startswith('Face_') or n in ('NeckSkin', 'Hair') or not (taste['bridge'] or taste['brow_ridge'] or taste.get('smooth')): continue
    a = j['accessors'][p['attributes']['POSITION']]; q = get(p['attributes']['POSITION']).astype(float); close = np.nonzero((np.abs(q[:, 1] - EY) < .8 * D) & (q[:, 2] > EZ - .35 * D) & (np.abs(q[:, 0]) < W))[0]
    if not len(close): continue
    ahead = skin0[:, 2] > EZ - .6 * D; was, now = skin0[ahead], skin[ahead]      # how much further forward the skin is now, straight behind each point
    def depth_at(s, at): w = np.exp(-((s[:, :2] - at[:2]) ** 2).sum(1) / .0035 ** 2) + 1e-30; return (w * s[:, 2]).sum() / w.sum()
    if taste.get('outline'): q[close, 0] *= np.interp((q[close, 1] - EY) / D, LEVELS, RATIO)
    for i in close: q[i, 2] += .0010 * (abs(q[i, 0]) > .3 * EX) + max(depth_at(now, q[i]) - depth_at(was, q[i]), 0) * float(np.exp(-((skin0 - q[i]) ** 2).sum(1).min() / .012 ** 2))
    p['attributes']['POSITION'] = put(q)

# ---- 2. the skull: an egg behind the face, never outside the hair, hat or hood
others = []; 
for m, p, n in parts:
    if n.startswith('Face_') or n == 'Glow': continue
    P = get(p['attributes']['POSITION']).astype(float); T = tris(p); T = T[(P[T][:, :, 1].max(1) > CHIN - .15 * D) & (np.abs(P[T][:, :, 0]).max(1) < 2.2 * D)]
    if len(T) and n not in ('NeckSkin', 'BodySkin'): others.append(P[T])
others = np.concatenate(others or [np.array([[1., EY, 1.], [1., EY + 1e-4, 1.], [1., EY, 1.0001]])[None]])      # a bare base has nothing on its head: one speck, far to the side
def strike(o, d, A):
    """How far each ray goes before the first of the triangles."""
    best = np.full(len(d), 9.); e1, e2 = A[:, 1] - A[:, 0], A[:, 2] - A[:, 0]; s = o - A[:, 0]; q = np.cross(s, e1)
    for i in range(0, len(d), 48):
        h = np.cross(d[i:i + 48, None], e2[None]); a = (e1 * h).sum(-1); a = np.where(np.abs(a) < 1e-12, 1e-12, a); u = (s * h).sum(-1) / a; v = (d[i:i + 48, None] * q[None]).sum(-1) / a; t = (e2 * q).sum(-1) / a; best[i:i + 48] = np.where((u >= 0) & (v >= 0) & (u + v <= 1) & (t > .01), t, 9.).min(1)
    return best
head_top = skin[:, 1].max(); full = head_top > EY + .95 * D; front_z = np.percentile(skin[(np.abs(skin[:, 0]) < .1 * D) & (skin[:, 1] > EY + .3 * D)][:, 2], 95)
top = (head_top - EY) * SKULL['tall'] if full else 1.42 * D; HEART = np.array((0, EY + .30 * D, front_z - SKULL['deep'] * D / 2)); R = np.array((W * SKULL['wide'], top - .30 * D, SKULL['deep'] * D / 2)); rows, cols = 26, 48
el = np.linspace(np.pi / 2, -np.radians(62), rows); az = np.arange(cols) / cols * 2 * np.pi; d = np.stack([np.cos(el)[:, None] * np.sin(az), np.sin(el)[:, None] * np.ones(cols), np.cos(el)[:, None] * np.cos(az)], -1); low = d[..., 1] < 0
size = np.where(low[..., None], R * (.93, 1.04, .90), R); far = 1 / np.linalg.norm(d / size, axis=-1); D2 = d.reshape(-1, 3)
far = np.minimum(far, strike(HEART, D2, skin[SKIN_T]).reshape(far.shape) - .0022); cover = strike(HEART, D2, others).reshape(far.shape); far = np.minimum(far, np.where(cover < .55 * D, 9., cover - .0025))
for _ in range(6): far = np.minimum(far, (far + np.roll(far, 1, 1) + np.roll(far, -1, 1) + np.vstack([far[:1], far[:-1]]) + np.vstack([far[1:], far[-1:]])) / 5)
G = (HEART + d * far[..., None]).reshape(-1, 3); quads = [(r * cols + c, (r + 1) * cols + c, (r + 1) * cols + (c + 1) % cols, r * cols + (c + 1) % cols) for r in range(rows - 1) for c in range(cols)]; T = np.array([t for a, b, c, e in quads for t in ((a, b, c), (a, c, e))]); f = np.cross(G[T[:, 1]] - G[T[:, 0]], G[T[:, 2]] - G[T[:, 0]]); mid = G[T].mean(1)
if (f * (mid - HEART)).sum() < 0: T = T[:, ::-1]
ball = unit(d.reshape(-1, 3) / R)
bald = (mid[:, 1] < EY - .10 * D - .35 * np.maximum(HEART[2] - mid[:, 2], 0)) | (mid[:, 2] > HEART[2] + .62 * R[2]) & (mid[:, 1] < EY + .45 * D)      # skin shows below the hairline and on the brow
colour = lambda file, box: np.median(cv2.imread(f'{WHERE}/{file}.png')[..., :3][box].reshape(-1, 3), 0)[::-1] / 255
linear = lambda c: np.where(c < .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
tone = colour('skin', np.s_[300:420, 400:620])
if any(n == 'Hair' for *_, n in parts): hair = np.percentile(cv2.imread(f'{WHERE}/hair.png')[..., 2::-1].reshape(-1, 3), 35, 0) / 255
else: hair = (lambda b: np.median(b[b[..., 3] > 200][:, 2::-1], 0) / 255)(cv2.imread(f'{WHERE}/brow.png', -1))
JOINT = [j['nodes'][k]['name'] for k in j['skins'][0]['joints']].index('Head'); common = dict(POSITION=put(G), NORMAL=put(ball), TANGENT=put(np.concatenate([ball, np.ones((len(G), 1))], 1), shape='VEC4'), TEXCOORD_0=put(np.zeros((len(G), 2)), shape='VEC2'), JOINTS_0=put(np.tile([JOINT, 0, 0, 0], (len(G), 1)), 5121, 'VEC4'), WEIGHTS_0=put(np.tile([1., 0, 0, 0], (len(G), 1)), shape='VEC4')); prims = []
for title, c, which in (('Scalp', hair * .80, ~bald), ('NeckSkin', tone, bald)):
    if not which.any(): continue
    k = next((i for i, m in enumerate(j['materials']) if m['name'] == title), None)
    if k is None: k = len(j['materials']); j['materials'].append(dict(name=title, doubleSided=True, pbrMetallicRoughness=dict(baseColorFactor=[*linear(c).tolist(), 1.], metallicFactor=0)))
    prims.append(dict(attributes=dict(common), indices=put(T[which].reshape(-1, 1), 5125, 'SCALAR', 34963), material=k))
j['meshes'].append(dict(name='Skull', primitives=prims)); owner = next(n for n in j['nodes'] if 'mesh' in n); j['nodes'].append(dict(name='Skull', mesh=len(j['meshes']) - 1, skin=owner['skin'])); at = len(j['nodes']) - 1; old = j['nodes'].index(owner)
next(q for q in [n.get('children', []) for n in j['nodes']] + [s['nodes'] for s in j['scenes']] if old in q).append(at); print('LOOK skull', len(T), 'triangles, back at', round(G[:, 2].min(), 3), 'top', round(G[:, 1].max(), 3))

# ---- 3. light's own normals: clothes without facets, hair as one full shape
for m, p, n in parts:
    if n.startswith('Face_'): continue
    P, N = get(p['attributes']['POSITION']).astype(float), get(p['attributes']['NORMAL']).astype(float); smooth = clean(P, N, tris(p), .003 if n == 'Metal' else .010)
    if n == 'Hair':
        cell = .02; box = np.floor(P / cell).astype(int); keys, at = np.unique(box, axis=0, return_inverse=True); at = at.ravel(); mean = np.zeros((len(keys), 3)); np.add.at(mean, at, P); count = np.bincount(at)[:, None]; mean /= count; full_ = np.sqrt(count); heart = np.zeros_like(P)
        for i in range(0, len(P), 2000): w = bell(np.linalg.norm(P[i:i + 2000, None] - mean[None], axis=2), .055) * full_.T; heart[i:i + 2000] = w @ mean / w.sum(1, keepdims=True)      # measured at every point, or the light shows steps
        on_head = 1 - ease(1.05, 1.5, np.linalg.norm((P - HEART) / R, axis=1))[:, None]; puff = unit(unit((P - HEART) / R ** 2 * R.mean() ** 2) * on_head + unit(P - heart) * (1 - on_head)); k_ = taste['hair_form']; smooth = unit(puff * (1 - k_) + smooth * k_)
    set_light(p, smooth)

# ---- 4. the shadow of fringe, hood and goggles on the face, for a light from the left, ahead and the right (R, G, B)
def fill(shape, at, values, T, nearest=None):
    out = np.full((*shape, values.shape[1]), np.nan); best = np.full(shape, -9.)
    for t in T:
        p = at[t]; x0, y0 = np.maximum(np.floor(p.min(0)).astype(int), 0); x1, y1 = np.minimum(np.ceil(p.max(0)).astype(int) + 1, (shape[1], shape[0])); a, b, c = p; det = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(det) < 1e-9 or x1 <= x0 or y1 <= y0: continue
        yy, xx = np.mgrid[y0:y1, x0:x1]; u = ((b[1] - c[1]) * (xx - c[0]) + (c[0] - b[0]) * (yy - c[1])) / det; v = ((c[1] - a[1]) * (xx - c[0]) + (a[0] - c[0]) * (yy - c[1])) / det; s = (u > -.01) & (v > -.01) & (u + v < 1.01); w = np.stack([u, v, 1 - u - v], -1) @ values[t]
        if nearest is not None: s &= w[..., nearest] > best[y0:y1, x0:x1]; best[y0:y1, x0:x1][s] = w[..., nearest][s]
        out[y0:y1, x0:x1][s] = w[s]
    return out
M = 512; place = fill((M, M), get(face['Face_skin']['attributes']['TEXCOORD_0']).astype(float) * M, skin, SKIN_T); ok = ~np.isnan(place[..., 0]); place = np.nan_to_num(place); layers = []; A = others[(others[..., 2].max(1) > HEART[2]) & (others[..., 1].min(1) < head_top + .5 * D)]; flat = A.reshape(-1, 3); each = np.arange(len(flat)).reshape(-1, 3); S = 420; scale = S / (3.0 * D)
for turn in (38, 0, -38):
    a, up = np.radians(turn), np.radians(34); L = np.array((np.sin(a) * np.cos(up), np.sin(up), np.cos(a) * np.cos(up))); X = unit(np.cross((0, 1, 0), L)); Y = np.cross(L, X); view = lambda p: np.stack([(p - HEART) @ X * scale + S / 2, S / 2 - (p - HEART) @ Y * scale + .15 * S * 0], -1); depth = fill((S, S), view(flat), (flat @ L)[:, None], each, 0)[..., 0]; depth = np.nan_to_num(depth, nan=-9.).astype(np.float32)
    q = view(place.reshape(-1, 3)).astype(np.float32).reshape(M, M, 2); there = cv2.remap(depth, q[..., 0], q[..., 1], cv2.INTER_NEAREST, borderValue=-9.); gap = there - place @ L; layers.append(((gap > .0015) & (gap < .45 * D) & ok).astype(np.float32))
im = np.dstack(layers[::-1]); im = cv2.morphologyEx(cv2.morphologyEx(im, cv2.MORPH_CLOSE, np.ones((5, 5))), cv2.MORPH_OPEN, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (17, 17))); im = np.clip((cv2.GaussianBlur(im, (0, 0), 2.6) - .5) * 2.2 + .5, 0, 1); im = cv2.resize(cv2.GaussianBlur(im, (0, 0), .8), (1024, 1024), interpolation=cv2.INTER_CUBIC); cv2.imwrite(WHERE + '/shade.png', (np.clip(im, 0, 1) * 255).round().astype('uint8')); print('LOOK shaded share of the face', [round(float(l[ok].mean()), 2) for l in layers])

# ---- 5. the size of the whole head and how low it sits, last of all, so everything above still measures the head it knows
EAR_Z = EZ - 1.05 * D      # the face gets shallower from just before the ears
def resized(q, share=1., shallow=True):
    s = np.asarray(share, float).reshape(-1, 1); k = q.copy()
    if shallow: k[:, 2] = np.where(k[:, 2] > EAR_Z, EAR_Z + (k[:, 2] - EAR_Z) * taste['face_depth'], k[:, 2])
    return q + s * (JOINT_AT + (k - JOINT_AT) * taste['head_size'] - (0, taste['head_down'], taste['head_back']) - q)
JOINT_AT = -np.linalg.inv(get(j['skins'][0]['inverseBindMatrices']).reshape(-1, 4, 4)[JOINT].T.astype(float)[:3, :3]) @ get(j['skins'][0]['inverseBindMatrices']).reshape(-1, 4, 4)[JOINT].T.astype(float)[:3, 3]
if taste['head_size'] != 1 or taste['head_down'] or taste['head_back'] or taste['face_depth'] != 1:
    done = {}
    for m in j['meshes']:
        for p in m['primitives']:
            n = j['materials'][p['material']]['name']; a = p['attributes']['POSITION']
            if not (n.startswith('Face_') or n in ('Hair', 'Scalp', 'NeckSkin')): continue
            q = get(a).astype(float); whole = n != 'NeckSkin' or m.get('name') == 'Skull'; share = np.ones(len(q)) if whole else ease(CHIN + .12 * D, CHIN + .60 * D, q[:, 1])      # the neck stays in its collar and only its top follows
            if a not in done: done[a] = put(resized(q, share, n != 'Hair'))
            p['attributes']['POSITION'] = done[a]
            for t in p.get('targets', []):
                if 'POSITION' in t:
                    if ('t', t['POSITION']) not in done: done['t', t['POSITION']] = put(get(t['POSITION']) * taste['head_size'] * (1, 1, taste['face_depth']))
                    t['POSITION'] = done['t', t['POSITION']]
    print('LOOK head resized: chin now', round(float(resized(np.array([[0, CHIN, 0.]]))[0, 1]), 3))

j['asset'].setdefault('extras', {})['finished_head'] = 1; save(BODY)

# ---- things lying on the skin, such as a smudge or a scar in gear.glb, move along with it
GEAR, FIRST = WHERE + '/gear.glb', KEEP + '/gear_unfinished.glb'
if os.path.exists(GEAR):
    j, blob = load(GEAR)
    if j['asset'].get('extras', {}).get('finished_head'): j, blob = load(FIRST)
    else: shutil.copyfile(GEAR, FIRST)
    moved = 0
    for n in j['nodes']:
        if 'mesh' not in n or not n['name'].startswith('Head__') or 'translation' in n: continue
        for p in j['meshes'][n['mesh']]['primitives']:
            a = j['accessors'][p['attributes']['POSITION']]; q = get(p['attributes']['POSITION']).astype(float)
            if np.sqrt(((q[:, None] - skin0[None]) ** 2).sum(-1).min(1)).max() > .012 or q[:, 2].min() < EZ - .5 * D: continue
            new = resized(shaped(q)).astype('<f4'); v = j['bufferViews'][a['bufferView']]; at = v.get('byteOffset', 0) + a.get('byteOffset', 0); blob[at:at + new.nbytes] = new.tobytes(); a.update(min=new.min(0).tolist(), max=new.max(0).tolist()); moved += 1; print('LOOK moved with the skin:', n['name'])
    j['asset'].setdefault('extras', {})['finished_head'] = 1; save(GEAR)
