"""What was strung, propped and nailed up between the houses of Granvale. Written in the map's own places: north is -Z.
Run: blender -b --factory-startup -P street.py"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
OCHRE = "b8843e"; m = Model("street", 5); r = m.rnd
def pole(a, h, lean=.35, w=.13):
    a = V((a[0], -.2, a[1])); b = a + V((r.uniform(-lean, lean), h + .2, r.uniform(-lean, lean))); m.beam(a, b, w, color=OCHRE, solid=True); m.tube([b + V((0, -.12, 0)) + V((math.cos(i), 0, math.sin(i))) * w * .75 for i in range(8)], .02, "canvas", "c0a878", 4, 0); return b
def spread(corners, sag, color, rips=3): m.tarp(*corners, sag, color, rips)
# Over the start, high enough to frame the view of the city rather than hide it.
a, b = pole((-5.2, 49), 8.4), pole((5.4, 50.5), 8.); spread([(-7.4, 8.6, 45.), b + V((0, 0, -3.8)), b, a], .7, "a8553a"); m.beam((5.6, -.2, 46.8), b + V((0, 0, -3.8)), .12, color=OCHRE)
# The mechanic's yard: faded cloth from the roof down to leaning poles.
a, b = pole((-11.4, 34.2), 4.9), pole((-7., 33.4), 4.1); spread([(-18., 4.6, 34.), (-18., 4.5, 29.6), V((-10.6, 4.3, 30.2)), a], .7, "b98a68"); m.beam((-10.4, -.2, 30.6), (-10.6, 4.35, 30.2), .13, color=OCHRE, solid=True)
# The court before the bar: orange over teal, as the light falls through.
p = [pole((6.2, 25.8), 5.4), pole((6.4, 20.4), 4.5), pole((6.1, 15.2), 5.2), pole((9.4, 26.6), 5.8)]
spread([(12.4, 6., 26.), p[3], p[0], p[1]], .6, "c07a4a", 4); spread([(12.4, 5.2, 21.6), p[1] + V((0, .1, 0)), p[2], (12.4, 4.9, 14.8)], .75, "7fa8a0", 4); spread([(13., 7.4, 25.), (13., 7., 19.), p[1] + V((1.4, 1.9, 0)), p[0] + V((.9, 1.7, 0))], .7, "9ab0a4", 3); m.beam((7.6, -.2, 20.8), p[1] + V((1.4, 1.95, 0)), .1, color=OCHRE)
# Farther along the street, low on both sides so the middle stays open.
for side, z0, z1, out, h, c in ((-1, -1.5, 4., 3.4, 4.4, "8a7a5a"), (1, -4.5, -11., 3.2, 4.8, "7f9a92"), (-1, -11., -17., 3., 5., "a8553a"), (1, 30.4, 39., 3., 4.7, "a89070"), (-1, -30., -40., 3.4, 4.6, "7a8a90"), (-1, 42., 51., 3., 5., "b0a080")):
    x = side * 7.; u, v = pole((side * (7.2 - out), z0), h - 1.), pole((side * (7. - out), z1), h - .8); spread([(x, h + .3, z0), (x, h, z1), v, u], .6, c, 3)
spread([(-7., 9.2, -14.), (7., 8.8, -15.), (6.6, 8.4, -19.5), (-7., 8.9, -19.)], 1., "a89a80", 5); spread([(26., 6.4, 16.), (33., 6.8, 15.), (33., 6., 8.), (25., 5.8, 9.)], .9, "a8553a", 4)
# Cables, bulbs on strings, and washing.
for i in range(34): z = r.uniform(-42, 48); m.cable((-r.uniform(6.5, 9), r.uniform(6., 10.5), z), (r.uniform(6.5, 9), r.uniform(6., 10.5), z + r.uniform(-7, 7)), r.uniform(.4, 1.6), r.uniform(.012, .035))
for i in range(12): z = r.uniform(-30, 28); m.cable((r.uniform(14, 20), r.uniform(6, 9), z), (r.uniform(32, 38), r.uniform(5, 9), z + r.uniform(-8, 8)), r.uniform(.6, 1.6), .02)
def bulbs(a, b, sag=.7, n=9, color=WARM):
    a, b = V(a), V(b); m.cable(a, b, sag, .012)
    for i in range(1, n): t = i / n; q = a.lerp(b, t) - V((0, sag * 4 * t * (1 - t) + .1, 0)); m.cyl(q, q + V((0, .08, 0)), .025, "iron", sides=5); m.ball(q - V((0, .05, 0)), .055, "glass", color, 6, glow=1.)
    m.note("glows", move(*(a.lerp(b, .5) - V((0, sag, 0)))), color=color, size=(b - a).length * .45)
bulbs((-6.8, 5.2, 9.), (6.6, 4.6, 10.4)); bulbs((6.2, 5., 25.8), (12.3, 4.4, 17.), .5); bulbs((-6.8, 5.6, -8.), (6.8, 5.2, -5.)); bulbs((6.4, 4.4, 15.2), (12.3, 3.6, 24.), .5, 8); bulbs((-6.9, 5.8, -27.), (6., 6., -31.)); bulbs((25., 4.8, 4.), (33.6, 5.4, -4.)); bulbs((-6.8, 5.2, 36.), (6.6, 5., 33.))
def washing(a, b):
    a, b = V(a), V(b); m.cable(a, b, .25, .012); d = (b - a).normalized(); l = (b - a).length; x = .4
    while x < l - .8:
        u, h = r.uniform(.4, .8), r.uniform(.6, 1.2); t = (x + u / 2) / l; q = a + d * x - V((0, t * (1 - t), 0)); m.sheet(lambda s, k: q + d * s * u + V((-d.z, 0, d.x)) * math.sin(s * 5 + k * 3) * .07 * k - V((0, k * h, 0)), 4, 4, "canvas", r.choice(["a8553a", "7f9a92", "c0b090", "6a7a90", "b98a68", "8a5a5a"]), None, (u, h)); x += u + r.uniform(.08, .5)
washing((24.6, 3.4, -13.), (32., 3.6, -9.)); washing((-7., 6.4, -21.), (6.6, 6.8, -24.)); washing((25., 3.2, 24.), (33., 3.5, 20.)); washing((-29., 3.6, -6.), (-33.6, 3.6, 3.)); washing((7.4, 3.2, 19.), (11.9, 3.1, 24.8))
# Boards over the mud, where people walk most.
def boards(x, z, n, a=0., long=2.6):
    with m.at(move(x, 0, z) @ turn(y=a)):
        for i in range(n):
            if r.random() < .9: m.box((r.uniform(-.12, .12), .035 + r.uniform(0, .02), (i - n / 2) * .3), (long * r.uniform(.8, 1.1), .045, .25), "wood", r.choice(["a08468", "8a7058", "b09478"]), turn(y=r.uniform(-4, 4), z=r.uniform(-1, 1)), along="x")
        for e in (-1, 1): m.box((e * long * .36, .015, 0), (.12, .05, n * .3), "wood", "5a4a3a", along="z")
for x, z, n, a, l in ((9.2, 20., 26, 0, 5.4), (5.4, 35.2, 8, 0, 1.9), (-5.4, 1.6, 12, 0, 2.4), (-9., 24.6, 9, 24, 3.4), (5., 3.6, 9, 0, 2.2), (1.4, 27., 7, 12, 3.), (-1.6, -9., 8, -10, 3.2), (22., 11.6, 26, 90, 2.4), (28., -6., 10, 0, 3.), (.6, -38., 12, 4, 4.2), (-3.4, 44., 6, 0, 2.4)): boards(x, z, n, a, l)
# The tram's old rails run down the street and out under the bridge.
for e in (-.72, .72): m.box((4.8 + e, .03, -18.), (.08, .12, 62.), "iron", "a09080", cell=6)
for i in range(52): m.box((4.8, .0, -48.4 + i * 1.18), (2.3, .08, .22), "wood", "5a4a3a")
# Pipes that cross overhead, dripping, and one that lies along the west side.
m.tube([(-7.2, 0, -19.6), (-7.2, 7.4, -19.6), (7.4, 7.8, -20.2), (7.4, 0, -20.2)], .34, "rust", "b0a090", 12, 1., flange=2.6, solid=True); m.tube([(-7.2, 6.6, -18.8), (7.4, 6.9, -19.4)], .18, "iron", "9a7a4a", 9, flange=2.2)
m.tube([(-6.6, .35, 41.), (-6.6, .35, 36.4), (-19., .35, 36.4), (-19., 3.4, 36.4), (-31., 3.4, 36.4), (-31., 3.4, 12.)], .28, "rust", PLAIN, 10, 1., flange=2.4, solid=True); m.tube([(24.6, 0, 27.), (24.6, 5.6, 27.), (24.6, 5.6, -24.), (31., 5.6, -24.)], .24, "rust", "a89a8a", 10, 1., flange=3.)
for z in (22., 8., -8.): m.beam((24.6, -.1, z), (24.6, 5.4, z), .12, look="iron", color="6a5a4e", solid=True)
# Crooked street lamps.
def lamp(x, z, h=4.4, way=1, color=WARM, power=1.8):
    m.tube([(x, -.1, z), (x + r.uniform(-.1, .1), h, z), (x + way * .9, h + .2, z)], .06, "iron", "6a625a", 7, .4); m.lathe((x, 0, z), (0, 1, 0), [(.18, 0), (.14, .3), (.08, .4)], "iron", sides=10); m.solid((x, 1.5, z), (.2, 3, .2)); m.lampshade((x + way * .85, h - .05, z), .22, color, power, 11., .22)
lamp(-5., 40., 4.4, 1); lamp(3.2, -2., 4.2, -1); lamp(-4.9, -29., 4.6, 1); lamp(27., 3., 4., 1); lamp(-4.6, 13., 4.6, 1, "ffcf90")
m = Model("overlook", 6); r = m.rnd # Where people go to look at the city they cannot enter.
for i in range(5): m.box((0, .12, i * .32 - .7), (9.6, .08, .29), "planks", "9a8468", along="x")
m.solid((0, .06, 0), (9.6, .2, 1.7)); m.rail((-4.8, .16, -.9), (4.8, .16, -.9)); m.box((-1.2, .62, .2), (2.2, .08, .5), "planks", "8a6a4a", solid=True, along="x"); [m.box((x, .38, .2), (.1, .44, .42), "wood") for x in (-2.1, -.3)]; m.lathe((2.6, .15, -.4), (0, 1, 0), [(.16, 0), (.05, .1), (.05, 1.2)], "iron", sides=10); m.cyl((2.6, 1.3, -.1), (2.5, 1.5, -.9), .09, "iron", "a8823e", .13, 12); m.prop("bottle", (-.6, .67, .2), color="6a8a5a"); m.prop("crate", (3.9, .16, .3), turn(y=18), "a08868", .8)
m.beam((-4.7, .1, .6), (-4.8, 3.2, .6), .1, color=OCHRE); m.lampshade((-4.4, 2.8, .6), .16, power=1.2, reach=7, drop=.25)
m = Model("pump", 7); m.lathe((0, 0, 0), (0, 1, 0), [(1.5, 0), (1.5, .55), (1.25, .55), (1.25, .2), (.001, .2)], "stone", "a89a88", 18); m.solid((0, .28, 0), (2.7, .56, 2.7)); m.cyl((0, .1, 0), (0, 1.9, 0), .17, "iron", "4a6a60", sides=12); m.ball((0, 1.95, 0), .22, "iron", "4a6a60"); m.tube([(0, 1.45, 0), (0, 1.45, .75), (0, 1.1, .8)], .07, "iron", "4a6a60"); m.tube([(0, 1.8, -.1), (0, 2.2, -.5), (0, 1.3, -1.1)], .04, "iron"); m.prop("bucket", (.1, .2, .85)); m.prop("bucket", (1.9, 0, .5)); m.prop("bucket", (1.7, 0, 1.1)); m.solid((0, 1.2, 0), (.5, 2., .5))
export("street")
