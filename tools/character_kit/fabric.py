"""Says which clothes are woven and how their threads run:   python fabric.py <name>     (make.py fabric <name> also imports the result)

Reads art/characters/<name>/fabric.json, which gives up to three fabrics as red, green and blue:
  {"red": {"parts": ["trousers_l", "cargo*"]}, "green": {"colors": ["c87a80"]}, "none": {"colors": ["2e2626"], "boxes": [[x0, x1, y0, y1, z0, z1]]}}
`parts` are garment names, for outfits built from pieces (work/map_Body_tag.npy). `colors` are for sculpted outfits: every dot of
paint.png joins the nearest color named, so also name what is not cloth under "none". `boxes` are places in metres that are never woven.
What red, green and blue are woven as (wool, knit...) is set on the character's scene, under Fabric.

Writes fabric.png beside paint.png, and the place on the cloth in metres into body.glb (TEXCOORD_1), threads running up each piece.
Run it again after anything rewrites body.glb. make.py does so by itself."""
import sys, os, json, struct
sys.path.append(os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv'))
import cv2, numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

GAME = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))).replace('\\', '/')
NAME = sys.argv[1]
HERE, OUT = f'{GAME}/art/characters/{NAME}', f'{GAME}/characters/{NAME}'
ASK = json.load(open(HERE + '/fabric.json', encoding='utf-8'))
SIZE = 1024
KIND = {5121: 'u1', 5123: '<u2', 5125: '<u4', 5126: '<f4'}
WIDE = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}

raw = open(OUT + '/body.glb', 'rb').read()
long_ = struct.unpack('<I', raw[12:16])[0]
j = json.loads(raw[20:20 + long_])
B = bytearray(raw[28 + long_:])


def get(i):
    a = j['accessors'][i]
    v = j['bufferViews'][a['bufferView']]
    c = WIDE[a['type']]
    return np.frombuffer(bytes(B), KIND[a['componentType']], a['count'] * c, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, c)


def lay_threads(P, U, T):
    """The place of each point on its piece of cloth, in metres. Pieces are turned so their threads run up the body."""
    _, same = np.unique(np.round(np.concatenate([P * 2e4, U * 65536], 1)).astype(np.int64), axis=0, return_inverse=True)
    same = same.ravel()
    t = same[T]
    n = same.max() + 1
    piece = connected_components(coo_matrix((np.ones(len(t) * 2), (np.r_[t[:, 0], t[:, 1]], np.r_[t[:, 1], t[:, 2]])), shape=(n, n)))[1][same]
    e1, e2 = P[T[:, 1]] - P[T[:, 0]], P[T[:, 2]] - P[T[:, 0]]
    u1, u2 = U[T[:, 1]] - U[T[:, 0]], U[T[:, 2]] - U[T[:, 0]]
    area = np.linalg.norm(np.cross(e1, e2), axis=1)
    flat = u1[:, 0] * u2[:, 1] - u1[:, 1] * u2[:, 0]
    ok = (np.abs(flat) > 1e-12) & (area > 1e-12)
    # How height changes across the picture. Its direction there is where the threads should run.
    up = np.zeros((len(T), 2))
    up[ok, 0] = (e1[ok, 1] * u2[ok, 1] - e2[ok, 1] * u1[ok, 1]) / flat[ok]
    up[ok, 1] = (e2[ok, 1] * u1[ok, 0] - e1[ok, 1] * u2[ok, 0]) / flat[ok]
    mine = piece[T[:, 0]]
    count = piece.max() + 1
    add = lambda values: np.bincount(mine[ok], values[ok], count)
    way = np.stack([add(up[:, 0] * area), add(up[:, 1] * area)], 1)
    weak = np.linalg.norm(way, axis=1) < 1e-12
    way[weak] = (0, 1)
    way /= np.linalg.norm(way, axis=1, keepdims=True)
    scale = np.sqrt(add(area) / np.maximum(add(np.abs(flat)), 1e-12))
    mirrored = np.where(add(flat) < 0, -1.0, 1.0)      # so slanted ribs lean the same way on every piece
    side = np.stack([way[:, 1], -way[:, 0]], 1) * mirrored[:, None]
    place = np.stack([(U * side[piece]).sum(1), (U * way[piece]).sum(1)], 1) * scale[piece][:, None]
    points = np.maximum(np.bincount(piece, minlength=count), 1)
    place[:, 1] += (np.bincount(piece, P[:, 1] - place[:, 1], count) / points)[piece]      # neighbors begin at nearly the same height
    place[:, 0] -= (np.bincount(piece, place[:, 0], count) / points)[piece]
    return place.astype(np.float32), count


def where_woven(P, U, T):
    """fabric.png: red, green and blue for the three weaves."""
    paint = cv2.imread(OUT + '/paint.png')[..., :3]
    names = [k for k in ('red', 'green', 'blue') if k in ASK]
    out = np.zeros((*paint.shape[:2], 3), np.uint8)
    if any('parts' in ASK[k] for k in names) and not os.path.exists(HERE + '/work/map_Body_tag.npy') and os.path.exists(OUT + '/fabric.png'):
        print('LOOK the working files of this outfit are not on this computer, so fabric.png stays as it is')
        return cv2.imread(OUT + '/fabric.png')[..., ::-1]
    if any('parts' in ASK[k] for k in names):
        parts = next(json.load(open(f)) for f in (HERE + '/work/outfit_parts.json', HERE + '/work/parts.json') if os.path.exists(f))
        parts = parts['names'] if isinstance(parts, dict) else parts
        tag = np.load(HERE + '/work/map_Body_tag.npy')[::-1]
        on, part = tag[..., 3] > .5, np.round(tag[..., 0]).astype(int)
        for k in names:
            want = [i for i, q in enumerate(parts) if any(q == a or (a.endswith('*') and q.startswith(a[:-1])) for a in ASK[k].get('parts', []))]
            out[..., 'red green blue'.split().index(k)] = (on & np.isin(part, want)) * 255
    if any('colors' in ASK[k] for k in names):
        every = [(k, c) for k in names + ['none'] for c in ASK.get(k, {}).get('colors', [])]
        rgb = np.array([[[int(c[i:i + 2], 16) for i in (4, 2, 0)] for _, c in every]], np.uint8)
        lab = cv2.cvtColor(rgb, cv2.COLOR_BGR2LAB)[0].astype(np.float32)
        seen = cv2.cvtColor(cv2.medianBlur(paint, 5), cv2.COLOR_BGR2LAB).astype(np.float32)
        near = np.argmin(np.stack([((seen - c) ** 2).sum(-1) for c in lab]), 0)
        for channel, k in enumerate(('red', 'green', 'blue')):
            mine = [i for i, (q, _) in enumerate(every) if q == k]
            if mine:
                out[..., channel] = np.maximum(out[..., channel], np.isin(near, mine) * np.uint8(255))
    middle = P[T].mean(1)
    for x0, x1, y0, y1, z0, z1 in ASK.get('none', {}).get('boxes', []):
        inside = ((middle > (x0, y0, z0)) & (middle < (x1, y1, z1))).all(1)
        shape = np.round(U[T[inside]] * out.shape[0]).astype(np.int32)
        blank = np.zeros(out.shape[:2], np.uint8)
        for triangle in shape:
            cv2.fillConvexPoly(blank, triangle, 1)
        out[blank > 0] = 0
    bare = (out.max(2) == 0)
    grown = cv2.dilate(out, np.ones((5, 5), np.uint8))      # past the edges of each piece, so no seam shows
    if 'tag' in locals():
        out = np.where((bare & ~on)[..., None], grown, out)
    out = cv2.resize(out, (SIZE, SIZE), interpolation=cv2.INTER_AREA)
    cv2.imwrite(OUT + '/fabric.png', out[..., ::-1])
    return out


done = False
for mesh in j['meshes']:
    for p in mesh['primitives']:
        if j['materials'][p['material']]['name'] != 'Paint':
            continue
        at = p['attributes']
        P, U = get(at['POSITION']).astype(float), get(at['TEXCOORD_0']).astype(float)
        T = get(p['indices']).reshape(-1, 3).astype(int)
        place, count = lay_threads(P, U, T)
        if 'TEXCOORD_1' in at:      # a second run writes over the first
            a = j['accessors'][at['TEXCOORD_1']]
            begin = j['bufferViews'][a['bufferView']].get('byteOffset', 0) + a.get('byteOffset', 0)
            B[begin:begin + place.nbytes] = place.tobytes()
        else:
            while len(B) % 4:
                B.append(0)
            j['bufferViews'].append(dict(buffer=0, byteOffset=len(B), byteLength=place.nbytes))
            B.extend(place.tobytes())
            j['accessors'].append(dict(bufferView=len(j['bufferViews']) - 1, componentType=5126, count=len(place), type='VEC2'))
            at['TEXCOORD_1'] = len(j['accessors']) - 1
        if not done:
            cover = where_woven(P, U, T)
        done = True
        print('LOOK fabric', NAME, count, 'pieces; share woven:', (cover > 127).mean((0, 1)).round(3))
if not done:
    print('No clothes with the material Paint in body.glb')
    sys.exit(1)
while len(B) % 4:
    B.append(0)
j['buffers'][0]['byteLength'] = len(B)
text = json.dumps(j, separators=(',', ':')).encode()
text += b' ' * (-len(text) % 4)
open(OUT + '/body.glb', 'wb').write(struct.pack('<4sII', b'glTF', 2, 28 + len(text) + len(B)) + struct.pack('<I4s', len(text), b'JSON') + text + struct.pack('<I4s', len(B), b'BIN\0') + bytes(B))
