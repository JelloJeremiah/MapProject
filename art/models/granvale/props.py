"""Small things that lie around Granvale. Each is modeled once and drawn many times.
Run: blender -b --factory-startup -P props.py [-- picture.jpg]"""
import sys, os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from kit import *
UP = (0, 1, 0)
m = Model("drum", 1); m.lathe((0, 0, 0), UP, [(.29, 0), (.29, .28), (.31, .3), (.29, .32), (.29, .58), (.31, .6), (.29, .62), (.29, .88), (.3, .9), (.27, .9), (.27, .87), (.001, .87)], "plate", PLAIN, 14); m.solid((0, .45, 0), (.5, .9, .5))
m = Model("crate", 2); m.box((0, .4, 0), (.78, .76, .78), "planks")
for e in (-1, 1):
    for y in (.05, .75): m.box((0, y, e * .4), (.84, .1, .05), "wood"); m.box((e * .4, y, 0), (.045, .09, .74), "wood")
    for k in (-1, 1): m.box((e * .37, .4, k * .4), (.1, .8, .05), "wood"); m.box((e * .4, .4, k * .37), (.05, .8, .1), "wood")
m.solid((0, .4, 0), (.84, .8, .84))
m = Model("barrel", 3); m.lathe((0, 0, 0), UP, [(.26, 0), (.33, .25), (.35, .45), (.33, .65), (.26, .9), (.24, .9), (.24, .86), (.001, .86)], "planks", "a08060", 14); [m.lathe((0, y, 0), UP, [(r, 0), (r, .05)], "iron", sides=14, caps=False) for y, r in ((.12, .31), (.42, .357), (.73, .32))]; m.solid((0, .45, 0), (.58, .9, .58))
m = Model("sack", 4); m.sheet(lambda u, v: V((math.cos(u * TAU) * (.3 * math.sin(v * 2.9 + .12) ** .6) * (1 + .1 * math.sin(u * 19)), v * .62, -math.sin(u * TAU) * (.24 * math.sin(v * 2.9 + .12) ** .6))), 14, 7, "canvas", "a08a6a", None, (1.4, .7)); m.cyl((0, .55, 0), (0, .72, 0), .06, "canvas", "a08a6a", .12, 8)
m = Model("toolbox", 5); m.box((0, .14, 0), (.55, .26, .26), "plate", "a33f2a", bevel=.02); m.tube([(-.2, .26, 0), (-.2, .36, 0), (.2, .36, 0), (.2, .26, 0)], .015, "iron", sides=5); m.beam((.4, .02, .2), (.75, .02, .32), .04, .02, "iron", "c0b8a8")
m = Model("jack", 6); m.box((0, .08, 0), (.3, .14, .9), "plate", "a8842e", bevel=.02); m.cyl((0, .1, .3), (0, .5, .3), .06, "iron", sides=8); m.beam((0, .12, -.4), (0, .8, -.95), .035, look="iron")
m = Model("bottle", 7); m.lathe((0, 0, 0), UP, [(.036, 0), (.038, .15), (.014, .21), (.014, .27), (.018, .275)], "glass", "ffffff", 7)
m = Model("jar", 8); m.lathe((0, 0, 0), UP, [(.055, 0), (.06, .12), (.045, .15)], "glass", "ffffff", 8, False); m.cyl((0, .15, 0), (0, .18, 0), .05, "iron", sides=8)
m = Model("can", 9); m.cyl((0, 0, 0), (0, .13, 0), .045, "plate", sides=8)
m = Model("mug", 10); m.cyl((0, 0, 0), (0, .1, 0), .04, "iron", "b0a898", sides=8); m.tube([(.04, .08, 0), (.075, .07, 0), (.075, .03, 0), (.04, .02, 0)], .007, "iron", sides=4)
m = Model("stool", 11); m.cyl((0, .66, 0), (0, .72, 0), .19, "wood", sides=12); [m.beam((math.cos(a) * .12, .66, math.sin(a) * .12), (math.cos(a) * .22, 0, math.sin(a) * .22), .035) for a in (.5, 2.1, 3.7, 5.2)]; m.lathe((0, .25, 0), UP, [(.19, 0), (.19, .02)], "iron", sides=10, caps=False); m.solid((0, .36, 0), (.36, .72, .36))
m = Model("chair", 12); m.box((0, .45, 0), (.42, .04, .42), "planks"); [m.beam((x * .18, 0 if z < 0 else 0, z * .18), (x * .18, .98 if z < 0 else .45, z * (.18 if z > 0 else .2)), .04) for x in (-1, 1) for z in (-1, 1)]; [m.box((0, y, -.2), (.38, .08, .02), "wood") for y in (.68, .86)]; m.solid((0, .3, 0), (.42, .6, .42))
m = Model("table", 13); m.cyl((0, .7, 0), (0, .76, 0), .52, "planks", sides=16); m.cyl((0, 0, 0), (0, .7, 0), .07, "iron", sides=8); m.cyl((0, 0, 0), (0, .04, 0), .3, "iron", sides=12); m.solid((0, .38, 0), (.9, .76, .9))
m = Model("bucket", 14); m.lathe((0, 0, 0), UP, [(.11, 0), (.15, .28), (.16, .29), (.135, .27), (.1, .02), (.001, .02)], "plate", "9aa09a", 12); m.tube([(.15, .27, 0), (.12, .4, .04), (-.12, .4, .04), (-.15, .27, 0)], .007, "iron", sides=4)
m = Model("pallet", 15); [m.box((0, .12, z * .11 - .5 + .06), (1.1, .025, .085), "wood") for z in range(9)]; [m.box((x, .055, 0), (.09, .1, 1.), "wood") for x in (-.48, 0, .48)]; m.solid((0, .07, 0), (1.1, .13, 1.))
m = Model("gas_bottle", 16); m.lathe((0, 0, 0), UP, [(.12, 0), (.13, .04), (.13, 1.05), (.1, 1.2), (.04, 1.27), (.04, 1.36), (.001, 1.36)], "plate", PLAIN, 12); m.solid((0, .65, 0), (.24, 1.3, .24))
m = Model("weeds", 17)
for i in range(16):
    a, l = i * 2.4, .16 + (i * 7 % 5) * .05; d = V((math.cos(a), 0, math.sin(a))); r = d.cross(V(UP)) * .018; b = d * .05; m.put([b - r, b + r, b + d * l * .4 + V((0, l, 0)) + r * .6, b + d * l * .4 + V((0, l, 0)) - r * .6, b + d * l * .9 + V((0, l * 1.35, 0))], [(0, 1, 2, 3), (3, 2, 4)], [[(0, 0)] * 4, [(0, 0)] * 3], "canvas", "8a8a50")
def gear(name, r, teeth, wide):
    m = Model(name, 18, False); o = []
    for i in range(teeth):
        for k, q in ((-.3, r * .9), (-.18, r), (.18, r), (.3, r * .9)): a = (i + k) * TAU / teeth; o.append((math.cos(a) * q, math.sin(a) * q))
    n = len(o); m.lathe((-wide / 2, 0, 0), (1, 0, 0), [(r * .22, 0), (r * .22, wide), (r * .1, wide), (r * .1, 0)], "iron", "8a7a5a", 12, False)
    a = [V((-wide / 2, y, z)) for z, y in o]; b = [p + V((wide, 0, 0)) for p in a]; inn = [V((-wide / 2, y, z)) * 1 for z, y in [(math.cos(i / n * TAU) * r * .74, math.sin(i / n * TAU) * r * .74) for i in range(n)]]; inb = [p + V((wide, 0, 0)) for p in inn]; pts = a + b + inn + inb
    fs = []
    for i in range(n): j = (i + 1) % n; fs += [(j, i, n + i, n + j), (i, j, 2 * n + j, 2 * n + i), (n + j, n + i, 3 * n + i, 3 * n + j), (2 * n + i, 2 * n + j, 3 * n + j, 3 * n + i)]
    m.put(pts, fs, [[(pts[i].z * .5, pts[i].y * .5) for i in f] for f in fs], "iron", "a08a58")
    for i in range(6): t = i * TAU / 6; m.beam((0, math.cos(t) * r * .15, math.sin(t) * r * .15), (0, math.cos(t) * r * .78, math.sin(t) * r * .78), wide * .6, r * .11, "iron", "8a7a5a")
gear("gear", .5, 18, .1); gear("pulley", .5, 60, .16)
m = Model("fan", 20, False); [m.box((0, math.cos(t) * .3, math.sin(t) * .3), (.02, .52, .2), "plate", "8a9088", M.Rotation(t, 4, "X") @ turn(y=28)) for t in [i * TAU / 4 for i in range(4)]]; m.cyl((-.06, 0, 0), (.06, 0, 0), .07, "iron", sides=8)
m = Model("mattress", 21); m.box((0, .12, 0), (.95, .2, 1.95), "canvas", "a89a80", bevel=.05); m.box((0, .24, .3), (1., .06, 1.3), "canvas", "6a4a42", bevel=.03); m.box((0, .26, -.75), (.6, .12, .34), "canvas", "c4b8a0", bevel=.05)
m = Model("plank_heap", 22)
for i in range(9): m.box((m.rnd.uniform(-.3, .3), .05 + i * .045, m.rnd.uniform(-.3, .3)), (.2, .035, m.rnd.uniform(1.6, 2.8)), "wood", t=turn(y=m.rnd.uniform(-28, 28), z=m.rnd.uniform(-3, 3)))
m = Model("scrap_small", 23)
for i in range(16):
    c = (m.rnd.gauss(0, .5), m.rnd.uniform(.03, .3), m.rnd.gauss(0, .5)); t = turn(m.rnd.uniform(-50, 50), m.rnd.uniform(0, 180), m.rnd.uniform(-40, 40)); k = m.rnd.random()
    if k < .4: m.box(c, (m.rnd.uniform(.3, .8), .02, m.rnd.uniform(.2, .6)), m.rnd.choice(["corrugated", "plate", "rust"]), m.rnd.choice(["8a7a68", "6a7a74", "a86a48"]), t)
    elif k < .75: d = V((m.rnd.uniform(-1, 1), m.rnd.uniform(0, .5), m.rnd.uniform(-1, 1))).normalized() * m.rnd.uniform(.3, .8); m.cyl(V(c) - d * .5, V(c) + d * .5, m.rnd.uniform(.02, .07), m.rnd.choice(["rust", "iron"]), sides=7)
    else: m.box(c, (.25, .18, .2), "iron", "8a8076", t, bevel=.03)
export("props")
if "--" in sys.argv[:-1]: picture(sys.argv[-1], 7)
