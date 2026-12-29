"""Weaves the game's fabrics thread by thread: art/materials/fabric.png, one square below the other.
Red and green are how the threads lean, blue is light and dark, and the see-through channel says which thread lies on top
(white runs up, black runs across), so shaders/fabric.gdshaderinc can let light run along it. Everything repeats seamlessly.

  python make_fabrics.py <project folder>      needs only NumPy; also saves test_output/small/fabrics.jpg if OpenCV is there

After adding a fabric: raise slices/vertical in fabric.png.import, and add it to PaintKit.Fabric and to the lists in fabric.gdshaderinc."""
import sys, os, zlib, struct
import numpy as np

SIZE = 1024
ORDER = ['linen', 'canvas', 'twill', 'wool', 'knit', 'satin']
DEPTH = dict(linen=1.0, canvas=1.25, twill=1.0, wool=.8, knit=1.3, satin=.35)      # how strongly the threads stand out


def smooth(a, b, x):
    q = np.clip((x - a) / (b - a), 0, 1)
    return q * q * (3 - 2 * q)


def waves(rng, count, length, finest):
    """For each thread, a soft random line along it that repeats. From about -1 to 1."""
    f = np.fft.rfftfreq(length, 1 / length)
    keep = np.exp(-(f / finest) ** 2)
    out = np.fft.irfft(np.fft.rfft(rng.standard_normal((count, length)), axis=1) * keep, length, axis=1)
    return np.clip(out / out.std() * .5, -1, 1)


def fuzz(rng, across, up):
    """Soft noise that repeats, with lumps as wide and high as asked, in dots."""
    fy, fx = np.fft.fftfreq(SIZE)[:, None], np.fft.rfftfreq(SIZE)[None]
    out = np.fft.irfft2(np.fft.rfft2(rng.standard_normal((SIZE, SIZE))) * np.exp(-((fx * across) ** 2 + (fy * up) ** 2) * 4), (SIZE, SIZE))
    return out / out.std()


def woven(rng, threads, on_top, slubs=.2, uneven=.1, wide=.92, twist=.06):
    """Threads over and under each other. on_top(i, j) says where the upright thread i covers the lying thread j."""
    cell = SIZE / threads
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) + .5
    top = on_top(*np.meshgrid(np.arange(threads), np.arange(threads), indexing='ij')).astype(np.float32) * 2 - 1
    sides = []
    for upright in (True, False):
        across, along = (x, y) if upright else (y, x)
        lines = waves(rng, threads, SIZE, 14)
        tone, thick = rng.normal(0, uneven, threads), 1 + waves(rng, threads, SIZE, 22) * slubs
        # Threads wander a little, or the cloth looks like graph paper.
        shift = waves(rng, threads, SIZE, 9) * .10
        i = (across // cell).astype(int) % threads
        a = (along - .5).astype(int)
        d = across / cell - np.floor(across / cell) - .5 - shift[i, a]
        k = along / cell - .5
        j = np.floor(k).astype(int)
        t = smooth(0, 1, k - j)
        order = top if upright else -top.T
        lift = order[i, j % threads] * (1 - t) + order[i, (j + 1) % threads] * t      # up over one thread, down under the next
        half = .5 * wide * thick[i, a]
        round_ = np.sqrt(np.clip(1 - (d / half) ** 2, 0, 1))
        fibers = np.sin((along / cell * 2.2 + d * (3 if upright else -3)) * 2 * np.pi) * twist
        high = np.where(np.abs(d) < half, round_ * .55 + lift * .45 + fibers * round_, -1.2)
        sides.append((high, 1 + tone[i] + lines[i, a] * uneven * .9))
    over = sides[0][0] > sides[1][0]
    high = np.maximum(sides[0][0], sides[1][0])
    return high, np.where(over, sides[0][1], sides[1][1]), over.astype(np.float32)


def linen(rng):
    return woven(rng, 128, lambda i, j: (i + j) % 2 == 0, .24, .13)


def canvas(rng):      # two and two together, thick and even
    return woven(rng, 128, lambda i, j: (i // 2 + j // 2) % 2 == 0, .10, .06, .98)


def twill(rng):      # steep diagonal ribs, as in trousers and coats
    high, tone, over = woven(rng, 128, lambda i, j: (i + j) % 4 != 0, .10, .07, .98, .04)
    return high, tone * np.where(over > .5, 1, 1.12), over


def wool(rng):      # a loose weave, brushed until its hairs lie over everything
    high, tone, over = woven(rng, 64, lambda i, j: (i + j) % 4 < 2, .22, .07)
    hair = fuzz(rng, 3, 12) * .5 + fuzz(rng, 12, 3) * .5
    return high * .45 + hair * .28, 1 + (tone - 1) * .5 + hair * .028 + fuzz(rng, 26, 26) * .025, over * .5 + .25


def knit(rng):      # columns of small Vs
    columns, rows = 48, 64
    wide, tall = SIZE / columns, SIZE / rows
    y, x = np.mgrid[0:SIZE, 0:SIZE].astype(np.float32) + .5
    u = np.abs(x / wide - np.floor(x / wide) - .5)
    high, tone = np.full((SIZE, SIZE), -.9, np.float32), np.ones((SIZE, SIZE), np.float32)
    shade = rng.normal(0, .045, (rows, columns))
    column = (x // wide).astype(int)
    for step in (-1, 0, 1):
        row = np.floor(y / tall).astype(int) + step
        v = y / tall - row - .5      # from -.5 at the top of a stitch to .5 at its foot
        middle = .27 - v * .23
        along = np.clip(v / .92, -1, 1)
        round_ = 1 - ((u - middle) / .20) ** 2 - along ** 4
        here = np.sqrt(np.clip(round_, 0, 1)) + v * .35
        here += np.sin((v * 2.5 + (u - middle) * 5) * 2 * np.pi) * .05
        better = (round_ > 0) & (here > high)
        high, tone = np.where(better, here, high), np.where(better, 1 + shade[row % rows, column], tone)
    return high, tone, np.full((SIZE, SIZE), .85)


def satin(rng):      # long floating threads, hardly ever tied down
    return woven(rng, 128, lambda i, j: (i * 3 + j) % 8 != 0, .05, .045, 1.04, .02)


def finish(name, high, tone, over):
    lean_x = (np.roll(high, 1, 1) - np.roll(high, -1, 1)) * .5 * DEPTH[name]
    lean_y = (np.roll(high, 1, 0) - np.roll(high, -1, 0)) * .5 * DEPTH[name]
    long_ = np.sqrt(1 + lean_x ** 2 + lean_y ** 2)
    low, top = np.quantile(high, .02), np.quantile(high, .98)
    shade = (.62 + .38 * smooth(0, .75, (high - low) / (top - low))) * tone
    shade = np.clip(.5 + (shade / shade.mean() - 1) * .5, 0, 1)      # .5 leaves the color as it is
    return np.stack([lean_x / long_ * .5 + .5, lean_y / long_ * .5 + .5, shade, over], -1)


def save_png(path, picture):
    high, wide, _ = picture.shape
    rows = np.concatenate([np.zeros((high, 1), np.uint8), picture.reshape(high, -1)], 1).tobytes()
    part = lambda kind, data: struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data))
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + part(b'IHDR', struct.pack('>IIBBBBB', wide, high, 8, 6, 0, 0, 0)) + part(b'IDAT', zlib.compress(rows, 9)) + part(b'IEND', b''))


def preview(path, made):
    try:
        sys.path.append(os.environ.get('OPENCV_FOLDER', 'D:/ComfyUI-3D/opencv'))
        import cv2
    except ImportError:
        return
    tiles = []
    for one in made:
        near = one[:256, :256]
        n = near[..., :2] * 2 - 1
        light = np.clip(.75 + n @ np.array([-.55, -.55]), 0, 1.3) * (near[..., 2] * 2)
        far = cv2.resize(one[..., 2], (256, 256), interpolation=cv2.INTER_AREA)
        tiles.append(np.vstack([cv2.resize(light * .6, (420, 420), interpolation=cv2.INTER_CUBIC), cv2.resize(far, (420, 420))]))
    cv2.imwrite(path, np.clip(np.hstack(tiles) * 255, 0, 255).astype(np.uint8))


if __name__ == '__main__':
    project = sys.argv[1]
    made = [finish(name, *globals()[name](np.random.default_rng(40 + index))) for index, name in enumerate(ORDER)]
    save_png(project + '/art/materials/fabric.png', np.clip(np.concatenate(made) * 255 + .5, 0, 255).astype(np.uint8))
    os.makedirs(project + '/test_output/small', exist_ok=True)
    preview(project + '/test_output/small/fabrics.jpg', made)
    print('Made', ', '.join(ORDER))
