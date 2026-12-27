# Copies the painted pictures into the game and draws a clearer mouth line. python 3_pictures.py <work folder> <game folder>
import sys
from PIL import Image, ImageDraw, ImageFilter
W, O = sys.argv[1:3]
Image.open(W + '/jericho_paint.png').convert('RGB').save(O + '/paint.png', optimize=True)
for k in ('iris', 'brow', 'line'): Image.open(f'{W}/face_{k}.png').save(f'{O}/{k}.png', optimize=True)
for k in ('mouth', 'white'): Image.open(f'{W}/face_{k}.png').convert('RGB').save(f'{O}/{k}.png', optimize=True)
s = Image.open(W + '/face_skin.png').convert('RGB'); px = s.load(); n = s.size[0]
dark = [(x, y) for y in range(int(n * .70), int(n * .82)) for x in range(int(n * .36), int(n * .64)) if sum(px[x, y]) < 420]
x0, x1 = min(p[0] for p in dark), max(p[0] for p in dark); rows = {}
for x, y in dark: rows.setdefault(x, []).append(y)
print('mouth line', x0, x1, min(p[1] for p in dark), max(p[1] for p in dark))
m = Image.new('L', s.size, 0); d = ImageDraw.Draw(m)
for x in range(x0 - 4, x1 + 5):
    near = rows.get(min(rows, key=lambda q: abs(q - x))); y = sum(near) / len(near); t = 1 - abs((x - (x0 + x1) / 2) / ((x1 - x0) / 2 + 5)); r = 2.0 + 4.5 * min(1, t * 2.5)
    d.line([(x, y - r), (x, y + r)], fill=235)
m = m.filter(ImageFilter.GaussianBlur(1.2)); s.paste(Image.new('RGB', s.size, (112, 52, 46)), (0, 0), m); s.save(O + '/skin.png', optimize=True)
