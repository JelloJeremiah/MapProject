"""Makes props/parts/parts.glb: the pieces houses are finished with, for scripts/map_kit/house_parts.gd to choose and fit.
Run from the project's folder, 5 seconds:  blender -b --factory-startup -P art/models/parts/build.py
Then import. The word `picture` after `--` also draws them all to test_output/small/parts.jpg.

COVERINGS (roofs, clad walls) lie flat: x across, y out of the surface, z down the slope from 0. Several versions of one end
in _1, _2 and so on. Pieces that are STRETCHED to fit are 1 m long along x (ridges, gutters, hoods) or y (pipes, stacks).
Everything on a wall has the wall at z = 0 and faces +z; everything on a roof stands on y = 0.
Colors near white are multiplied by the color of the house; the others stay as they are."""
import sys, os, math
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'harbor'))
import bpy
from shapes import *
from math import sin, cos, pi, tau

HERE = os.getcwd()
WHITE, IRON, DARK, BRASS, GLASS = 'f4f2ee', '6a6c70', '34363a', 'b08a45', '26323a'
MODELS = []


def prop(f):
    MODELS.append(f); return f


def versions(count):
    def wrap(f):
        MODELS.extend((lambda n: lambda: f(n))(n) for n in range(1, count + 1)); return f
    return wrap


def face(m, points, out, mat, color, smooth=False):
    """One face, wound so that it is seen from `out`."""
    p = [V(q) for q in points]
    n = (p[1] - p[0]).cross(p[2] - p[0])
    m.add(p, [list(range(len(p)))[::1 if n.dot(V(out)) > 0 else -1]], mat, color, smooth)


def strip(m, line, z0, z1, mat, color, thick=.006, smooth=True, both=False, sag=None):
    """A profile in x and y, drawn out along z, with a visible lower edge. `sag(x, z)` bends it."""
    sag = sag or (lambda x, z: 0)
    steps = 3 if both or sag(0.3, .5) else 1
    for (xa, ya), (xb, yb) in zip(line, line[1:]):
        out = (ya - yb, xb - xa, 0)
        for k in range(steps):
            a, b = z0 + (z1 - z0) * k / steps, z0 + (z1 - z0) * (k + 1) / steps
            q = [(xa, ya + sag(xa, a), a), (xb, yb + sag(xb, a), a), (xb, yb + sag(xb, b), b), (xa, ya + sag(xa, b), b)]
            face(m, q, out, mat, color, smooth)
            if both: face(m, [(x, y - thick, z) for x, y, z in q], [-c for c in out], mat, color, smooth)
        for z, way in ((z1, 1), (z0, -1))[:2 if both else 1]:
            face(m, [(xa, ya + sag(xa, z), z), (xb, yb + sag(xb, z), z), (xb, yb + sag(xb, z) - thick, z), (xa, ya + sag(xa, z) - thick, z)], (0, 0, way), mat, color)


def rivets(m, spots, out='z', r=.013, color=WHITE, mat='SHEET'):
    for x, y, z in spots:
        r2 = turn(x=90) if out == 'z' else M.Identity(4)
        m.lathe([(r, 0), (r * .8, r * .55), (r * .3, r * .8)], at(x, y, z, r2), mat, color, 6, True, .05)


# --- Coverings ---

@versions(3)
def corrugated(n):
    m = Model('corrugated_%d' % n)
    wave = [(-.475 + i / 36 * .95, .017 * cos(i / 36 * 9 * tau)) for i in range(37)]
    bend = None if n < 3 else lambda x, z: .05 * max(0, x) * max(0, z / 1.9 - .55) * 4 + .012 * sin(z * 5 + x * 3) # One that a storm has lifted.
    strip(m, wave, 0, 1.9, 'SHEET_Z', rgb(WHITE, .1), .007, sag=bend)
    for z in (.95, 1.8):
        for x in (-.422, -.106, .211): m.lathe([(.014, 0), (.006, .009)], (x, .017, z), 'SHEET_Z', 'c8c4bc', 4)
    return m


@prop
def corrugated_free(): # Seen from both sides, for fences.
    m = Model('corrugated_free')
    strip(m, [(-.475 + i / 36 * .95, .017 * cos(i / 36 * 9 * tau)) for i in range(37)], 0, 1.9, 'SHEET_Z', rgb(WHITE, .1), .007, both=True)
    return m


@versions(2)
def seamed(n):
    m = Model('seamed_%d' % n) # Copper or steel with standing seams.
    tint = rgb(WHITE, .06)
    wob = .003 * n
    strip(m, [(-.26, .004), (-.13, .004 + wob), (0, .003), (.13, .004 + wob), (.26, .004)], 0, 2.4, 'SHEET_Z', tint)
    strip(m, [(.248, .004), (.253, .042), (.262, .047), (.271, .042), (.276, .004)], 0, 2.4, 'SHEET_Z', rgb(WHITE, .04), .004)
    face(m, [(-.26, .008, .02), (.26, .008, .02), (.26, .016, .035), (-.26, .016, .035)], (0, 1, -1), 'SHEET_Z', tint)
    for z in (.5, 1.2, 1.9): m.box((.012, .05, .05), (.281, .024, z), 'SHEET_Z', 'd8d4cc', .002)
    return m


@versions(3)
def tiles(n):
    m = Model('tiles_%d' % n) # Clay pantiles, five in a row.
    for k in range(5):
        x, tint, tip, slip = -.5 + k * .2, rgb(WHITE, .2), rnd.uniform(-.006, .008), rnd.uniform(-.012, .012)
        s = [(x - .012 + i / 9 * .224, .012 + (.05 * sin(min(1, i / 9 / .62) * pi) if i / 9 < .62 else -.012 * sin((i / 9 - .62) / .38 * pi))) for i in range(10)]
        strip(m, s, 0, .44 + slip, 'TILE', tint, .016, sag=lambda px, z: z * (.055 + tip))
    return m


@versions(3)
def slates(n):
    m = Model('slates_%d' % n)
    x = -.5
    while x < .49:
        w = min(rnd.uniform(.17, .29), .5 - x); w = .5 - x if .5 - x - w < .1 else w
        z = .36 + rnd.uniform(-.018, .014); y = .012 + rnd.uniform(0, .008); t = .015
        c, d = rnd.uniform(.005, .035), rnd.uniform(.005, .035); tint = rgb(WHITE, .2); a, b = x + .003, x + w - .003
        top = [(a, y - .01, 0), (b, y - .01, 0), (b, y + .02, z - d), (b - d, y + .022, z), (a + c, y + .022, z), (a, y + .02, z - c)]
        face(m, top, (0, 1, 0), 'SLATE', tint)
        edge = [V(p) for p in top[1:] + top[:1]]
        for p, q in zip(edge, edge[1:]):
            out = (q - p).cross(V((0, 1, 0))); out = -out if out.dot((p + q) / 2 - V((x + w / 2, y, z / 2))) < 0 else out
            face(m, [p, q, q - V((0, t, 0)), p - V((0, t, 0))], out, 'SLATE', tint)
        x += w
    return m


@versions(3)
def shakes(n):
    m = Model('shakes_%d' % n) # Split wood: uneven, cupped, thicker at the lower end.
    x = -.5
    while x < .49:
        w = min(rnd.uniform(.09, .2), .5 - x); w = .5 - x if .5 - x - w < .07 else w
        z, cup, tint, y = .46 + rnd.uniform(-.035, .02), rnd.uniform(-.004, .01), rgb(WHITE, .26), rnd.uniform(0, .01)
        strip(m, [(x + .003, y + cup), (x + w * .5, y), (x + w - .003, y + cup)], 0, z, 'WOOD_Z', tint, .022, False, sag=lambda px, pz: pz * .05)
        for px, way in ((x + .003, -1), (x + w - .003, 1)):
            face(m, [(px, y + cup, 0), (px, y + cup + z * .05, z), (px, y + cup + z * .05 - .022, z), (px, y + cup - .022, 0)], (way, 0, 0), 'WOOD_Z', tint)
        x += w
    return m


@versions(3)
def thatch(n):
    m = Model('thatch_%d' % n) # A thick coat of reed with a ragged lower edge.
    f = lambda i: .1 + .018 * sin(i * 1.7 + n * 2) + .01 * sin(i * 4.1 + n)
    N = 22
    for i in range(N):
        a, b = -.5 + i / N, -.5 + (i + 1) / N
        z, tint = .8 + rnd.uniform(-.05, .05), rgb(WHITE, .22); lift = rnd.uniform(0, .016)
        p = [(a, f(i) + lift, 0), (b, f(i + 1) + lift, 0), (b, f(i + 1) + .05 + lift, z), (a, f(i) + .05 + lift, z)]
        face(m, p, (0, 1, 0), 'REED_Z', tint)
        face(m, [p[3], p[2], (b, .02, z - .05), (a, .02, z - .05)], (0, 0, 1), 'REED_Z', rgb('b8a888', .2))
        for x, q, way in ((a, 0, -1), (b, 1, 1)): face(m, [p[q], p[3 - q], (x, .02, z - .05), (x, .02, 0)], (way, 0, 0), 'REED_Z', tint)
    for k in range(26):
        x, z = rnd.uniform(-.48, .48), rnd.uniform(.72, .84)
        m.tube([(x, .1, z - .3), (x + rnd.uniform(-.02, .02), rnd.uniform(.03, .15), z + rnd.uniform(.0, .06))], .007, 'REED_Z', WHITE, 3, vary=.3)
    return m


@versions(2)
def plates(n):
    m = Model('plates_%d' % n) # Riveted iron, slightly buckled.
    b = .008 * (1 if n == 1 else -.6)
    f = lambda u, v: (-.5 + u, .012 + b * sin(u * pi) * sin(v * pi), v)
    tint = rgb(WHITE, .14)
    for i in range(4):
        for j in range(4): face(m, [f(i / 4, j / 4), f((i + 1) / 4, j / 4), f((i + 1) / 4, (j + 1) / 4), f(i / 4, (j + 1) / 4)], (0, 1, 0), 'SHEET_Y', tint, True)
    m.box((1.0, .014, .075), (0, .021, .965), 'SHEET_Y', WHITE, .004); m.box((.075, .014, 1.0), (.465, .019, .5), 'SHEET_Y', WHITE, .004)
    rivets(m, [(-.45 + i * .1, .028, .965) for i in range(10)] + [(.465, .026, .05 + i * .1) for i in range(9)], 'y')
    return m


@versions(2)
def panels(n):
    m = Model('panels_%d' % n) # Clean molded panels with a shadow gap.
    m.box((1.188, .035, .988), (0, .02, .5), 'SMOOTH', WHITE, .006, .02)
    if n == 2:
        m.box((.34, .012, .1), (.34, .04, .84), 'SMOOTH', 'b8bcc0', .005)
        for k in range(4): m.box((.28, .014, .009), (.34, .046, .81 + k * .02), 'SMOOTH', DARK, 0)
    for x in (-.54, .54):
        for z in (.05, .95): m.lathe([(.016, 0), (.016, .004), (.008, .002)], (x, .037, z), 'SMOOTH', '8a9096', 8)
    return m


# --- Ridges and edges, 1 m along x ---

def cap(name, line, mat, extra=None, both=False):
    m = Model(name)
    tint = rgb(WHITE, .05)
    for (ya, za), (yb, zb) in zip(line, line[1:]):
        face(m, [(-.5, ya, za), (.5, ya, za), (.5, yb, zb), (-.5, yb, zb)], (0, zb - za, ya - yb), mat, tint, True)
        if both: face(m, [(-.5, ya - .006, za), (.5, ya - .006, za), (.5, yb - .006, zb), (-.5, yb - .006, zb)], (0, za - zb, yb - ya), mat, tint, True)
    if extra: extra(m)
    return m


@prop
def ridge_metal():
    return cap('ridge_metal', [(-.12, -.2), (-.02, -.09), (.05, -.05), (.075, 0), (.05, .05), (-.02, .09), (-.12, .2)], 'SHEET_X',
               lambda m: rivets(m, [(x, -.052, s * .13) for x in (-.4, -.13, .13, .4) for s in (-1, 1)], 'y', .014))


@prop
def ridge_tile():
    m = Model('ridge_tile')
    for k in range(3):
        a, tint = -.5 + k / 3, rgb(WHITE, .2)
        arc = [(.115 * sin(t / 8 * pi) - .05, -.15 * cos(t / 8 * pi)) for t in range(9)]
        for (ya, za), (yb, zb) in zip(arc, arc[1:]):
            face(m, [(a, ya, za), (a + .36, ya + .018, za), (a + .36, yb + .018, zb), (a, yb, zb)], (0, zb - za, ya - yb), 'TILE', tint, True)
        face(m, [(a + .36, y + .018, z) for y, z in arc], (1, 0, 0), 'TILE', tint)
    return m


@prop
def ridge_wood():
    m = Model('ridge_wood')
    for s in (-1, 1): m.box((1.0, .03, .2), at(0, .0, s * .085, turn(x=s * 40)), 'WOOD_X', WHITE, .005)
    return m


@prop
def ridge_thatch():
    m = Model('ridge_thatch')
    for s in (-1, 1):
        m.box((1.0, .07, .5), at(0, .02, s * .2, turn(x=s * 40)), 'REED_Z', WHITE, .02)
        for k in range(4): m.tube([(-.5 + k * .25, .1 - .0, s * .08), (-.375 + k * .25, -.1, s * .36), (-.25 + k * .25, .1, s * .08)], .011, 'WOOD_X', '9a8058', 4)
        m.tube([(-.5, -.11, s * .37), (.5, -.11, s * .37)], .013, 'WOOD_X', '9a8058', 4)
    return m


@prop
def ridge_smooth():
    return cap('ridge_smooth', [(-.1, -.17), (.035, -.07), (.045, 0), (.035, .07), (-.1, .17)], 'SMOOTH')


@prop
def gutter(): # Its back is at z = 0 and its rim at y = 0.
    arc = [(-.075 * sin(t / 8 * pi), .075 - .075 * cos(t / 8 * pi)) for t in range(9)]
    m = Model('gutter'); tint = rgb(WHITE, .05)
    for (ya, za), (yb, zb) in zip(arc, arc[1:]):
        q = [(-.5, ya, za), (.5, ya, za), (.5, yb, zb), (-.5, yb, zb)]; mid = V((0, (ya + yb) / 2, (za + zb) / 2 - .075))
        face(m, q, mid, 'SHEET_X', tint, True); face(m, [V(p) - mid.normalized() * .005 for p in q], -mid, 'SHEET_X', tint, True)
    m.tube([(-.5, .004, .152), (.5, .004, .152)], .009, 'SHEET_X', WHITE, 6)
    m.tube([(0, .01, .0), (0, -.04, .004), (0, -.083, .075), (0, -.04, .148), (0, .006, .154)], .009, 'IRON', IRON, 5)
    return m


@prop
def gutter_end():
    m = Model('gutter_end')
    face(m, [(0, -.077 * sin(t / 8 * pi), .075 - .077 * cos(t / 8 * pi)) for t in range(9)], (1, 0, 0), 'SHEET_X', rgb(WHITE))
    face(m, [(-.004, -.077 * sin(t / 8 * pi), .075 - .077 * cos(t / 8 * pi)) for t in range(9)], (-1, 0, 0), 'SHEET_X', rgb(WHITE))
    return m


@prop
def girder(): # Along x, its back at z = 0: an iron beam with flanges and rivets. 0.16 high.
    m = Model('girder')
    m.box((1.0, .16, .02), (0, 0, .012), 'IRON', WHITE, .002, .06)
    for s in (-1, 1): m.box((1.0, .022, .085), (0, s * .072, .045), 'IRON', WHITE, .004, .06)
    rivets(m, [(x, 0, .022) for x in (-.375, -.125, .125, .375)], 'z', .016, WHITE, 'IRON')
    return m


@prop
def trim_smooth(): # The same for clean houses.
    m = Model('trim_smooth'); m.box((1.0, .16, .085), (0, 0, .0425), 'SMOOTH', WHITE, .012, .02); return m


@prop
def rail_iron(): # A meter of railing, 1 m high.
    m = Model('rail_iron')
    m.tube([(-.5, .98, 0), (.5, .98, 0)], .024, 'IRON', WHITE, 8); m.tube([(-.5, .12, 0), (.5, .12, 0)], .014, 'IRON', WHITE, 6)
    m.tube([(-.5, .82, 0), (.5, .82, 0)], .012, 'IRON', WHITE, 6)
    for k in range(6): m.tube([(-.417 + k / 6, .12, 0), (-.417 + k / 6, .82, 0)], .009, 'IRON', WHITE, 5)
    for k in range(6): m.tube([(-.417 + k / 6 + .04 * cos(a / 8 * tau), .9 + .04 * sin(a / 8 * tau), 0) for a in range(8)], .006, 'IRON', WHITE, 4, True)
    m.lathe([(.034, 0), (.034, .02), (.02, .035), (.02, .98), (.036, 1.0), (.04, 1.035), (.02, 1.07), (0, 1.075)], (-.5, 0, 0), 'IRON', WHITE, 8)
    return m


@prop
def fence_post():
    m = Model('fence_post')
    m.lathe([(.035, -.4), (.035, 1.9), (.045, 1.9), (.045, 1.93), (0, 1.95)], (0, 0, 0), 'IRON', WHITE, 8)
    return m


# --- Pipes and stacks, 1 m along y, radius 1 cm for every cm asked for ---

@prop
def pipe():
    m = Model('pipe'); m.lathe([(.05, 0), (.05, 1)], (0, 0, 0), 'SHEET_Y', WHITE, 10); return m


@prop
def pipe_joint(): # Turns a corner at any angle.
    m = Model('pipe_joint')
    m.lathe([(.0, -.062), (.03, -.056), (.052, -.036), (.063, 0), (.052, .036), (.03, .056), (0, .062)], (0, 0, 0), 'SHEET_Y', WHITE, 10); return m


@prop
def pipe_band(): # Holds a pipe to a wall 9 cm behind it.
    m = Model('pipe_band')
    m.lathe([(.05, -.022), (.06, -.02), (.06, .02), (.05, .022)], (0, 0, 0), 'IRON', IRON, 10)
    m.box((.04, .035, .07), (0, 0, -.07), 'IRON', IRON, .004); m.box((.12, .05, .012), (0, 0, -.1), 'IRON', IRON, .003)
    return m


@prop
def pipe_flange():
    m = Model('pipe_flange'); m.lathe([(.05, -.016), (.082, -.016), (.082, .016), (.05, .016)], (0, 0, 0), 'IRON', IRON, 12)
    rivets(m, [(.067 * cos(a / 6 * tau), .016, .067 * sin(a / 6 * tau)) for a in range(6)], 'y', .009, IRON, 'IRON')
    return m


@prop
def valve():
    m = Model('valve')
    m.lathe([(.05, -.07), (.075, -.06), (.075, .06), (.05, .07)], (0, 0, 0), 'BRASS', BRASS, 10)
    m.tube([(0, 0, .05), (0, 0, .15)], .014, 'BRASS', BRASS, 6)
    m.tube([(.085 * cos(a / 14 * tau), .085 * sin(a / 14 * tau), .15) for a in range(14)], .011, 'IRON', '8a3a2c', 5, True)
    for a in range(4): m.tube([(0, 0, .15), (.085 * cos(a / 4 * tau), .085 * sin(a / 4 * tau), .15)], .007, 'IRON', '8a3a2c', 4)
    return m


@prop
def gauge():
    m = Model('gauge')
    m.lathe([(.03, 0), (.03, .03), (.085, .035), (.09, .07), (.075, .078), (.072, .066), (0, .066)], at(0, 0, 0, turn(x=90)), 'BRASS', BRASS, 16)
    m.lathe([(.07, .0), (0, .001)], at(0, 0, .068, turn(x=90)), 'PLAIN', 'e8e0cc', 16)
    m.box((.006, .055, .004), at(.012, .018, .073, turn(z=-35)), 'PLAIN', 'a03024', 0)
    for k in range(7): a = (-.75 + k / 6 * 1.5) * pi + pi / 2; m.box((.004, .014, .002), at(.055 * cos(a), .055 * sin(a), .071, turn(z=math.degrees(a) - 90)), 'PLAIN', '202020', 0)
    return m


@prop
def stack_base():
    m = Model('stack_base')
    m.lathe([(.26, -.35), (.26, 0), (.21, .1), (.17, .16), (.17, .22), (.155, .24)], (0, 0, 0), 'SHEET_Y', WHITE, 14)
    rivets(m, [(.262 * cos(a / 10 * tau), -.03, .262 * sin(a / 10 * tau)) for a in range(10)], 'y'); return m


@prop
def stack():
    m = Model('stack')
    m.lathe([(.15, 0), (.15, .92), (.165, .925), (.165, .985), (.15, 1)], (0, 0, 0), 'SHEET_Y', WHITE, 14)
    m.box((.03, .9, .012), (0, .46, .152), 'SHEET_Y', WHITE, .003); return m


@prop
def stack_cowl():
    m = Model('stack_cowl')
    m.lathe([(.15, 0), (.17, .02), (.17, .07), (.15, .09), (.15, .14)], (0, 0, 0), 'SHEET_Y', WHITE, 14)
    for a in range(4): m.tube([(.14 * cos(a / 4 * tau), .1, .14 * sin(a / 4 * tau)), (.17 * cos(a / 4 * tau), .34, .17 * sin(a / 4 * tau))], .01, 'IRON', IRON, 5)
    m.lathe([(.29, .3), (.27, .325), (.13, .43), (.03, .47), (.03, .52), (0, .53)], (0, 0, 0), 'SHEET_Y', WHITE, 14)
    m.lathe([(0, .33), (.27, .3)], (0, 0, 0), 'SHEET_Y', '4a4846', 14); return m


@prop
def chimney_pot():
    m = Model('chimney_pot')
    m.lathe([(.17, 0), (.16, .05), (.125, .1), (.115, .38), (.14, .41), (.15, .45), (.135, .5), (.1, .5), (.095, .3)], (0, 0, 0), 'TILE', 'b8765a', 12); return m


# --- On the wall ---

@prop
def hood_metal(): # Over windows and doors, 1 m wide and stretched.
    m = Model('hood_metal')
    strip(m, [(-.5, .0), (.5, .0)], 0, .3, 'SHEET_Z', rgb(WHITE, .05), .008)
    m2 = Model('x'); m2.join(m, at(0, .1, 0, turn(x=24)))
    m2.name = 'hood_metal'
    face(m2, [(-.5, .1, 0), (.5, .1, 0), (.5, -.03, .27), (-.5, -.03, .27)], (0, -1, 0), 'SHEET_Z', rgb('8a8884'))
    m2.tube([(-.5, -.03, .275), (.5, -.03, .275)], .012, 'SHEET_X', WHITE, 6)
    for x in (-.42, .42): m2.tube([(x, -.16, .01), (x, -.12, .1), (x, -.03, .23)], .011, 'IRON', IRON, 5)
    return m2


@prop
def hood_stone():
    m = Model('hood_stone')
    line = [(-.09, 0), (-.09, .05), (-.02, .06), (.01, .11), (.05, .12), (.07, .1), (.11, 0)]
    for (ya, za), (yb, zb) in zip(line, line[1:]): face(m, [(-.5, ya, za), (.5, ya, za), (.5, yb, zb), (-.5, yb, zb)], (0, za - zb, yb - ya), 'STONE', rgb(WHITE, .04))
    for s in (-1, 1): face(m, [(s * .5, y, z) for y, z in line], (s, 0, 0), 'STONE', rgb(WHITE, .04))
    m.box((.15, .27, .15), (0, .0, .07), 'STONE', WHITE, .015); return m


@prop
def hood_smooth():
    m = Model('hood_smooth')
    m.box((1, .05, .26), (0, .03, .13), 'SMOOTH', WHITE, .015); m.box((.94, .012, .03), (0, .0, .2), 'GLOW', 'ffffff', 0, 0); return m


@prop
def sill_metal():
    m = Model('sill_metal'); m.box((1, .03, .16), at(0, 0, .07, turn(x=8)), 'SHEET_X', WHITE, .006)
    rivets(m, [(x, -.01, .15) for x in (-.4, -.2, 0, .2, .4)]); return m


@prop
def sill_stone():
    m = Model('sill_stone'); m.box((1, .1, .17), (0, -.03, .075), 'STONE', WHITE, .018); return m


@prop
def bars():
    m = Model('bars') # 1 by 1, stretched.
    for y in (-.44, 0, .44): m.box((1.0, .035, .012), (0, y, .05), 'IRON', IRON, .002)
    for k in range(6): m.tube([(-.42 + k * .168, -.5, .05), (-.42 + k * .168, .5, .05)], .011, 'IRON', IRON, 5)
    for x in (-.48, .48):
        for y in (-.44, .44): m.box((.04, .05, .06), (x, y, .025), 'IRON', IRON, .003)
    return m


@prop
def awning(): # Canvas on an iron frame, 1 m wide and stretched.
    m = Model('awning')
    m.sheet(lambda u, v: (-.5 + u, .0 - .42 * v - .035 * sin(v * pi) * (1 + .4 * sin(u * 9)), .02 + 1.05 * v), 10, 6, 'CANVAS', WHITE, .008, colors=lambda u, v: WHITE if int(u * 5.001) % 2 else 'b9b2a4')
    m.sheet(lambda u, v: (-.5 + u, -.42 - v * (.13 + .035 * cos(u * 5 * tau)), 1.07 + .02 * sin(u * 20) * v), 20, 1, 'CANVAS', WHITE, .006, colors=lambda u, v: WHITE if int(u * 5.001) % 2 else 'b9b2a4')
    for x in (-.49, .49): m.tube([(x, -.55, .01), (x, -.45, 1.05), (x, -.02, .02)], .012, 'IRON', IRON, 5)
    m.tube([(-.5, -.43, 1.06), (.5, -.43, 1.06)], .014, 'IRON', IRON, 6); return m


@prop
def lamp_steam():
    m = Model('lamp_steam')
    m.lathe([(.07, 0), (.07, .02), (.03, .04)], at(0, .12, 0, turn(x=90)), 'BRASS', BRASS, 10)
    m.tube([(0, .12, .02), (0, .2, .12), (0, .2, .24), (0, .13, .28)], .013, 'BRASS', BRASS, 6)
    m.lathe([(.03, .13), (.13, .06), (.135, .045), (.03, .11)], (0, 0, .28), 'SHEET_Y', '5a7068', 12)
    m.lathe([(0, -.07), (.045, -.05), (.06, 0), (.045, .05), (.03, .08)], (0, 0, .28), 'GLOW', 'ffffff', 10)
    for a in range(5): m.tube([(.062 * cos(a / 5 * tau), .06, .28 + .062 * sin(a / 5 * tau)), (.07 * cos(a / 5 * tau), 0, .28 + .07 * sin(a / 5 * tau)), (0, -.085, .28)], .005, 'IRON', DARK, 4)
    return m


@prop
def lamp_old():
    m = Model('lamp_old')
    m.tube([(0, .02, .0), (0, .14, .04), (0, .2, .16), (0, .17, .25)], .012, 'IRON', DARK, 5); m.tube([(0, -.06, 0), (0, .02, .08), (0, .17, .13)], .009, 'IRON', DARK, 5)
    m.lathe([(.09, .1), (.02, .15), (.02, .17)], (0, 0, .25), 'IRON', DARK, 4); m.lathe([(.06, -.14), (.085, -.12), (.08, -.11)], (0, 0, .25), 'IRON', DARK, 4)
    m.lathe([(.05, -.11), (.062, .09)], (0, 0, .25), 'GLOW', 'ffffff', 4, False)
    for a in range(4): m.tube([(.075 * cos(a / 4 * tau), -.12, .25 + .075 * sin(a / 4 * tau)), (.088 * cos(a / 4 * tau), .1, .25 + .088 * sin(a / 4 * tau))], .007, 'IRON', DARK, 4)
    return m


@prop
def lamp_strip():
    m = Model('lamp_strip'); m.box((.07, .6, .05), (0, 0, .025), 'SMOOTH', '7a8288', .012); m.box((.03, .52, .02), (0, 0, .052), 'GLOW', 'ffffff', .006, 0); return m


@prop
def sign_blade(): # Hangs out over a lane.
    m = Model('sign_blade')
    m.tube([(0, .46, 0), (0, .46, .92)], .014, 'IRON', DARK, 6); m.tube([(0, .2, 0), (0, .3, .2), (0, .45, .42)], .009, 'IRON', DARK, 5)
    m.box((.03, .02, .02), (0, .46, .0), 'IRON', DARK, .002)
    for z in (.22, .78): m.tube([(0, .45, z), (0, .36, z)], .006, 'IRON', DARK, 4)
    m.box((.045, .5, .74), (0, .1, .5), 'WOOD_Z', WHITE, .012)
    for s in (-1, 1):
        m.tube([(s * .026, .1 + .14 * sin(a / 18 * tau), .5 + .14 * cos(a / 18 * tau)) for a in range(18)], .014, 'BRASS', BRASS, 5, True)
        for a in range(8): m.box((.02, .05, .035), at(s * .026, .1 + .165 * sin(a / 8 * tau), .5 + .165 * cos(a / 8 * tau), turn(x=-math.degrees(a / 8 * tau) - 90)), 'BRASS', BRASS, .004)
    return m


@prop
def sign_glow(): # A lit board flat on the wall, 1 m wide and stretched.
    m = Model('sign_glow'); m.box((1, .34, .07), (0, 0, .035), 'SMOOTH', '3a4046', .02)
    m.tube([(-.44, -.11, .078), (.44, -.11, .078), (.44, .11, .078), (-.44, .11, .078)], .009, 'GLOW', 'ffffff', 5, True, 0)
    x = -.34
    while x < .3:
        w = rnd.choice((.04, .07, .1)); m.box((w, rnd.choice((.04, .09)), .012), (x + w / 2, rnd.choice((-.03, 0, .03)), .076), 'GLOW', 'ffffff', 0, 0); x += w + .035
    return m


@prop
def louver():
    m = Model('louver')
    for s in (-1, 1): m.box((.04, .5, .07), (s * .28, 0, .035), 'SHEET_Y', WHITE, .005); m.box((.6, .04, .07), (0, s * .25, .035), 'SHEET_X', WHITE, .005)
    for k in range(6): m.box((.54, .012, .075), at(0, -.18 + k * .073, .035, turn(x=38)), 'SHEET_X', WHITE, .002)
    m.box((.54, .48, .01), (0, 0, .006), 'PLAIN', '18191b', 0); return m


@prop
def meter_box():
    m = Model('meter_box')
    m.box((.34, .46, .16), (0, 0, .085), 'SHEET_Y', WHITE, .014); m.box((.29, .41, .012), (0, 0, .17), 'SHEET_Y', WHITE, .005)
    m.box((.03, .08, .025), (.11, 0, .185), 'IRON', DARK, .005); m.box((.4, .02, .2), (0, .245, .1), 'SHEET_X', WHITE, .004)
    m.lathe([(.05, 0), (.052, .012), (.04, .014)], at(-.05, .1, .176, turn(x=90)), 'BRASS', BRASS, 12)
    m.tube([(-.08, -.23, .08), (-.08, -.42, .08), (-.08, -.5, .0)], .018, 'IRON', IRON, 6); m.tube([(.06, .24, .08), (.06, .42, .07), (.06, .5, 0)], .014, 'IRON', DARK, 6); return m


@prop
def fan_unit(): # A cooler on brackets.
    m = Model('fan_unit')
    m.box((.8, .58, .3), (0, 0, .24), 'SMOOTH', 'd4d2ca', .025)
    m.lathe([(.23, 0), (.24, .02), (.21, .03), (.2, -.02), (0, -.02)], at(-.12, 0, .39, turn(x=90)), 'SMOOTH', '3a3e42', 18)
    for r in (.06, .11, .16, .205): m.tube([(-.12 + r * cos(a / 16 * tau), r * sin(a / 16 * tau), .412) for a in range(16)], .005, 'IRON', DARK, 4, True)
    for a in range(5): m.box((.05, .17, .006), at(-.12 + .1 * cos(a / 5 * tau), .1 * sin(a / 5 * tau), .385, turn(z=math.degrees(a / 5 * tau) - 90) @ turn(y=25)), 'SMOOTH', '6a7076', 0)
    for k in range(7): m.box((.18, .01, .012), (.26, -.18 + k * .06, .392), 'SMOOTH', '6a7076', 0)
    for x in (-.3, .3): m.box((.035, .035, .4), (x, -.31, .2), 'IRON', IRON, .004); m.tube([(x, -.5, .01), (x, -.32, .36)], .011, 'IRON', IRON, 5)
    m.tube([(.38, -.1, .15), (.47, -.16, .12), (.47, -.6, .05), (.47, -.68, 0)], .016, 'PLAIN', '2a2a2c', 6); return m


@prop
def door_iron(): # Doors are 1 m wide and 2.1 m high around the middle, with the hinge at -x.
    m = Model('door_iron'); m.box((1, 2.1, .045), (0, 0, 0), 'SHEET_Y', WHITE, .006)
    for s in (-1, 1):
        for y in (-1.0, -.32, .36, 1.0): m.box((.96, .075, .014), (0, y, s * .028), 'SHEET_X', 'd8d4cc', .003)
        for x in (-.46, .46): m.box((.075, 2.08, .014), (x, 0, s * .027), 'SHEET_Y', 'd8d4cc', .003)
        for y in (-1.0, -.32, .36, 1.0):
            for k in range(8): m.lathe([(.012, 0), (.007, .009)], at(-.42 + k * .12, y, s * .034, turn(x=90 * s)), 'SHEET_Y', WHITE, 5)
        m.tube([(.38, -.12, s * .03), (.38, -.12, s * .08), (.38, .1, s * .08), (.38, .1, s * .03)], .012, 'BRASS', BRASS, 6)
        m.lathe([(.13, 0), (.13, .012), (.1, .02), (.1, .004), (0, .004)], at(0, .68, s * .022, turn(x=90 * s)), 'BRASS', BRASS, 16)
        m.lathe([(.1, 0), (0, .001)], at(0, .68, s * .027, turn(x=90 * s)), 'GLASS', GLASS, 16)
    return m


@prop
def door_smooth():
    m = Model('door_smooth'); m.box((1, 2.1, .05), (0, 0, 0), 'SMOOTH', WHITE, .01, .02)
    for s in (-1, 1):
        m.box((.1, 1.3, .006), (.26, .2, s * .027), 'GLASS', GLASS, .002); m.box((.03, .5, .03), (.42, -.05, s * .045), 'SMOOTH', 'c8ccd0', .008)
        m.box((.94, .012, .004), (0, -.72, s * .026), 'SMOOTH', '7a8288', 0)
    return m


# --- On the roof ---

@prop
def vent_turbine():
    m = Model('vent_turbine')
    m.lathe([(.17, -.25), (.17, .12), (.14, .14)], (0, 0, 0), 'SHEET_Y', WHITE, 12)
    for a in range(14):
        b = a / 14 * tau; p = [(.14, .14, 0), (.215, .22, .12), (.235, .31, .22), (.19, .4, .32), (.07, .47, .4)]
        for (r, y, t), (r2, y2, t2) in zip(p, p[1:]):
            q = [(r * cos(b + t), y, r * sin(b + t)), (r2 * cos(b + t2), y2, r2 * sin(b + t2)), (r2 * cos(b + t2 + .3), y2, r2 * .93 * sin(b + t2 + .3)), (r * cos(b + t + .3), y, r * .93 * sin(b + t + .3))]
            out = (cos(b + t), 0, sin(b + t)); face(m, q, out, 'SHEET_Y', rgb(WHITE, .05)); face(m, q, [-c for c in out], 'SHEET_Y', rgb('8a8884', .05))
    m.lathe([(.08, .46), (.08, .48), (.02, .5), (0, .51)], (0, 0, 0), 'SHEET_Y', WHITE, 10); return m


@prop
def vent_pipe():
    m = Model('vent_pipe'); m.lathe([(.11, -.25), (.11, .0), (.065, .05), (.065, .5)], (0, 0, 0), 'SHEET_Y', WHITE, 10)
    m.lathe([(.14, .47), (.13, .5), (0, .58)], (0, 0, 0), 'SHEET_Y', WHITE, 10); return m


@prop
def tank(): # Riveted water tank on legs.
    m = Model('tank'); r = .55
    m.lathe([(0, .62), (r, .62), (r, .64), (r, 1.7), (r * .96, 1.74), (r * .5, 1.9), (.12, 1.97), (.12, 2.03), (0, 2.05)], (0, 0, 0), 'SHEET_Y', WHITE, 20)
    for y in (.72, 1.17, 1.62):
        m.lathe([(r, y - .035), (r + .015, y - .03), (r + .015, y + .03), (r, y + .035)], (0, 0, 0), 'SHEET_Y', 'd8d4cc', 20)
        for a in range(20): m.lathe([(.013, 0), (.008, .01)], at(0, y, 0, turn(y=a * 18)) @ at(0, 0, r + .014, turn(x=90)), 'SHEET_Y', WHITE, 5)
    for a in range(4):
        x, z = .42 * cos(a / 4 * tau + pi / 4), .42 * sin(a / 4 * tau + pi / 4); m.box((.07, 1.05, .07), (x, .1, z), 'IRON', IRON, .008)
        x2, z2 = .42 * cos((a + 1) / 4 * tau + pi / 4), .42 * sin((a + 1) / 4 * tau + pi / 4); m.tube([(x, .1, z), (x2, .56, z2)], .012, 'IRON', IRON, 5); m.tube([(x, .56, z), (x2, .1, z2)], .012, 'IRON', IRON, 5)
    m.tube([(.2, .64, r - .1), (.2, .3, r - .1), (.2, -.3, r - .1)], .035, 'SHEET_Y', WHITE, 8)
    for y in range(6): m.box((.26, .018, .02), (-.1, .72 + y * .18, r + .07), 'IRON', IRON, 0)
    for x in (-.23, .03): m.box((.02, 1.1, .03), (x, 1.17, r + .07), 'IRON', IRON, .002)
    m.solid((1.05, 1.7, 1.05), (0, 1.1, 0)); return m


@prop
def antenna():
    m = Model('antenna'); m.tube([(0, -.25, 0), (0, 2.1, 0)], .017, 'IRON', IRON, 6)
    m.tube([(-.55, 1.85, 0), (.55, 1.85, 0)], .01, 'IRON', IRON, 5)
    for k in range(6): h = .32 - k * .035; m.tube([(-.5 + k * .2, 1.85, -h), (-.5 + k * .2, 1.85, h)], .006, 'IRON', IRON, 4)
    for a in range(3): m.tube([(0, 1.4, 0), (.7 * cos(a / 3 * tau), -.2, .7 * sin(a / 3 * tau))], .004, 'IRON', DARK, 3)
    return m


@prop
def dish():
    m = Model('dish'); m.tube([(0, -.25, 0), (0, .5, 0)], .03, 'IRON', IRON, 8)
    t = at(0, .62, .08, turn(x=55)); prof = [(0, 0), (.15, .02), (.3, .08), (.42, .17)]
    m.lathe(prof, t, 'SMOOTH', 'e0ded6', 20); m.lathe([(.42, .175), (.3, .09), (.15, .03), (0, .01)], t, 'SMOOTH', 'e8e6de', 20)
    p = [t @ V(q) for q in ((.38, .15, 0), (0, .42, 0), (-.38, .15, 0))]; m.tube(p, .008, 'IRON', DARK, 4); m.box((.06, .06, .09), p[1], 'SMOOTH', '4a4e54', .01); return m


@prop
def skylight(): # Lies in the roof's slope.
    m = Model('skylight')
    for s in (-1, 1): m.box((.07, .16, 1.1), (s * .42, .1, .55), 'SHEET_Z', WHITE, .01); m.box((.9, .16, .07), (0, .1, .55 + s * .52), 'SHEET_X', WHITE, .01)
    m.box((.8, .02, 1.0), (0, .13, .55), 'GLASS', GLASS, 0, 0)
    for x in (-.13, .13): m.box((.03, .05, 1.0), (x, .14, .55), 'SHEET_Z', WHITE, .004)
    return m


@prop
def solar():
    m = Model('solar')
    m.box((1.0, .035, 1.6), (0, .15, .8), 'SMOOTH', 'aab0b6', .008, 0); m.box((.95, .01, 1.55), (0, .168, .8), 'GLASS', '182440', 0, 0)
    for i in range(1, 6): m.box((.004, .004, 1.55), (-.475 + i * .158, .174, .8), 'SMOOTH', '8a96a4', 0)
    for i in range(1, 10): m.box((.95, .004, .004), (0, .174, .025 + i * .155), 'SMOOTH', '8a96a4', 0)
    for x in (-.4, .4): m.box((.04, .13, 1.4), (x, .07, .8), 'SMOOTH', '6a7076', .004)
    return m


@prop
def mast(): # Clean, with a light on top.
    m = Model('mast'); m.lathe([(.07, -.25), (.07, .1), (.04, .14), (.025, 1.7), (.04, 1.72), (.04, 1.76)], (0, 0, 0), 'SMOOTH', 'c8ccd0', 10)
    m.lathe([(.035, 1.76), (.04, 1.8), (.03, 1.85), (0, 1.87)], (0, 0, 0), 'GLOW', 'ffffff', 10)
    for y, r in ((1.1, .16), (1.3, .11)): m.lathe([(r, y), (r, y + .05), (.03, y + .05)], (0, 0, 0), 'SMOOTH', 'e4e6e8', 14)
    return m


@prop
def finial():
    m = Model('finial'); m.lathe([(.06, -.1), (.05, .06), (.03, .1), (.055, .17), (.055, .21), (.02, .27), (.012, .55), (0, .62)], (0, 0, 0), 'IRON', DARK, 8); return m


def main():
    for ob in list(bpy.data.objects): bpy.data.objects.remove(ob)
    obs = [f().out() for f in MODELS]
    path = os.path.join(HERE, 'props', 'parts', 'parts.glb')
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_yup=True, export_apply=True, export_animations=False, export_vertex_color='ACTIVE', export_all_vertex_colors=False)
    print('PARTS', len(obs), 'models', sum(len(o.data.polygons) for o in obs), 'faces', os.path.getsize(path) // 1024, 'kB')
    if 'picture' in sys.argv: picture(obs)


def picture(obs):
    for ob in list(bpy.data.objects):
        if '_solid' in ob.name: bpy.data.objects.remove(ob)
    for mat in bpy.data.materials:
        mat.use_nodes = True; nodes, links = mat.node_tree.nodes, mat.node_tree.links
        a = nodes.new('ShaderNodeVertexColor'); a.layer_name = 'Color'
        links.new(a.outputs[0], next(n for n in nodes if n.type == 'BSDF_PRINCIPLED').inputs['Base Color'])
    x = z = row = 0
    for ob in obs:
        flat = ob.dimensions.z < .3 and ob.dimensions.y > .3
        w = max(ob.dimensions.x, .4) + .35
        if x + w > 15: x, z = 0, z - row - .5; row = 0
        ob.rotation_euler = (.7 if flat else 0, 0, .45); ob.location = (x + w / 2, z, 0); x += w; row = max(row, ob.dimensions.y * .7 + ob.dimensions.z * .6, .7)
    sun = bpy.data.objects.new('s', bpy.data.lights.new('s', 'SUN')); sun.data.energy = 3; sun.rotation_euler = (.7, .3, .6)
    cam = bpy.data.objects.new('c', bpy.data.cameras.new('c')); cam.data.type = 'ORTHO'; cam.data.ortho_scale = 16.5
    cam.location = (7.5, z / 2 - 30, 24); cam.rotation_euler = (math.radians(52), 0, 0)
    s = bpy.context.scene
    for o in (sun, cam): s.collection.objects.link(o)
    s.camera = cam; s.render.engine = 'BLENDER_EEVEE'; s.render.resolution_x, s.render.resolution_y = 1500, 1100
    s.world = bpy.data.worlds.new('w'); s.world.use_nodes = True; s.world.node_tree.nodes['Background'].inputs[0].default_value = (.35, .42, .5, 1)
    s.render.image_settings.file_format = 'JPEG'; s.render.filepath = os.path.join(HERE, 'test_output', 'small', 'parts.jpg')
    bpy.ops.render.render(write_still=True)


main()
