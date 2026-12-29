"""What lies, hangs and steams between the houses of Granvale. Written in the map's own places: north is -Z. Run through build.py."""
from rooms import *
SAVE = globals().get("SAVE", True); OCHRE = "9a7444"; m = Model("street", 5); r = m.rnd
def pole(a, h, lean=.35, w=.13):
    a = V((a[0], -.2, a[1])); b = a + V((r.uniform(-lean, lean), h + .2, r.uniform(-lean, lean))); m.beam(a, b, w, color=OCHRE, solid=True); m.tube([b + V((0, -.12, 0)) + V((math.cos(i), 0, math.sin(i))) * w * .75 for i in range(8)], .02, "canvas", "c0a878", 4, 0); return b
def spread(corners, sag, color, rips=3): m.tarp(*corners, sag, color, rips)
PLAZA = 6. # The middle of the open yard where the lanes meet.
def flag(x, z, w, d, a): # Slabs carried off from some better street.
    with m.at(move(x, 0, z) @ turn(y=a)): plate(m, [(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2 - .15), (w / 2 - .2, d / 2), (-w / 2, d / 2)], -.15, r.uniform(.03, .05), "stone", r.choice(["85796a", "786d60", "8e8274"]), .015, turn(x=-90))
laid = []
for _ in range(2500):
    a, q, w, d = r.uniform(0, TAU), r.uniform(2.2, 9.4) , r.uniform(.8, 1.5), r.uniform(.7, 1.2); x, z = math.cos(a) * q, PLAZA + math.sin(a) * q
    if all(math.hypot(x - b, z - c) > (max(w, d) + k) * .56 for b, c, k in laid): laid.append((x, z, max(w, d))); flag(x, z, w, d, r.uniform(0, 360))
# The mechanic's yard: faded cloth from the roof down to leaning poles.
a, b = pole((-13.6, 21.6), 4.6), pole((-13.8, 16.2), 4.); spread([(-20.6, 4.5, 22.), (-20.6, 4.4, 16.2), b, a], .7, "a8553a")
# Between the bar and the store.
p = [pole((11.2, 21.8), 4.8), pole((10.2, 13.6), 4.4), pole((17.4, 21.), 5.2)]; spread([(17., 4.9, 14.2), p[2], p[0], p[1]], .7, "7f9a92", 4)
for side, z0, z1, out, h, c in ((-1, 29., 35., 3., 3.6, "8a7a5a"), (1, 34., 40., 3., 3.7, "a8553a"), (-1, 40., 46., 2.8, 3.8, "a89070"), (1, -21.5, -27., 2.6, 3.8, "7f9a92"), (-1, -24., -30., 3., 3.7, "a8553a"), (-1, -34., -40., 3., 3.6, "8a7a5a")):
    x = side * 9.3; u, v = pole((side * (9.4 - out), z0), h - .9), pole((side * (9.2 - out), z1), h - .7); spread([(x, h + .2, z0), (x, h, z1), v, u], .5, c, 3)
# Cables, and bulbs on strings that meet at the great boiler.
for i in range(16): z = r.uniform(28, 58); m.cable((-9.2, r.uniform(5., 6.4), z), (9.2, r.uniform(5., 6.4), z + r.uniform(-4, 4)), r.uniform(.4, 1.4), r.uniform(.012, .03))
for i in range(12): z = r.uniform(-40, -21); m.cable((-9., r.uniform(5., 6.4), z), (9.2, r.uniform(5., 6.4), z + r.uniform(-4, 4)), r.uniform(.4, 1.4), r.uniform(.012, .03))
for i in range(8): z = r.uniform(-28, 26); m.cable((26., r.uniform(5, 6), z), (36, r.uniform(4, 6), z + r.uniform(-5, 5)), r.uniform(.6, 1.4), .02); m.cable((-33.5, r.uniform(4., 5), z * .5), (-38.4, r.uniform(4, 6), z * .5 + r.uniform(-3, 3)), .6, .02)
def bulbs(a, b, sag=.7, n=9, color=WARM):
    a, b = V(a), V(b); m.cable(a, b, sag, .012)
    for i in range(1, n): t = i / n; q = a.lerp(b, t) - V((0, sag * 4 * t * (1 - t) + .1, 0)); m.cyl(q, q + V((0, .08, 0)), .025, "iron", sides=5); m.ball(q - V((0, .05, 0)), .055, "glass", color, 6, glow=1.)
    m.note("glows", move(*(a.lerp(b, .5) - V((0, sag, 0)))), color=color, size=(b - a).length * .45)
top = (0, 7.4, PLAZA)
for q in ((-20.6, 5., 9.), (-12.2, 5.2, -5.6), (11.4, 4.6, -7.), (16., 6.2, 6.), (11.4, 4., 21.8), (-9.4, 5., 28.6)): bulbs(top, q, .9, 12)
bulbs((-9.2, 5.6, 38.), (9.3, 5.2, 36.)); bulbs((-9.2, 5.4, 49.), (9.2, 5.8, 47.)); bulbs((-9., 5.4, -27.), (9.2, 5.2, -24.)); bulbs((-9., 5.2, -36.), (9.2, 5.4, -35.))
for a, b in (((26.2, 4.2, -2.), (36.4, 4.4, 0.)), ((-9.2, 6.2, 33.), (9.2, 6.6, 31.)), ((-9., 6.2, -33.), (9.2, 6., -31.)), ((-33.4, 4., 12.), (-38.2, 4.2, 16.))): laundry(m, a, b)
def boards(x, z, n, a=0., long=2.6):
    with m.at(move(x, 0, z) @ turn(y=a)):
        for i in range(n):
            if r.random() < .9: m.box((r.uniform(-.12, .12), .035 + r.uniform(0, .02), (i - n / 2) * .3), (long * r.uniform(.8, 1.1), .045, .25), "wood", r.choice(["a08468", "8a7058", "b09478"]), turn(y=r.uniform(-4, 4), z=r.uniform(-1, 1)), along="x")
        for e in (-1, 1): m.box((e * long * .36, .015, 0), (.12, .05, n * .3), "wood", "5a4a3a", along="z")
for x, z, n, a, l in ((0., 21., 16, 0, 3.4), (-14., 12.6, 14, 90, 2.6), (0., 33., 18, 3, 2.6), (-1.6, 45., 14, -4, 2.6), (-1., -8., 14, 8, 3.), (-10.4, -4.6, 9, 45, 2.6), (10.4, -6., 9, -45, 2.6), (.4, -20., 14, 0, 2.8), (-1., -37., 16, 3, 3.4), (10.6, 19.2, 9, -40, 2.2), (30., 20., 12, 20, 2.4), (30., -4., 12, 0, 2.4), (-36.4, -2., 12, 0, 2.2)): boards(x, z, n, a, l)
# The tram's old rails run up the north street and out under the bridge.
for e in (-.72, .72): m.box((4.8 + e, .03, -31.), (.08, .12, 36.), "iron", "a09080", cell=6)
for i in range(30): m.box((4.8, .0, -48.4 + i * 1.18), (2.3, .08, .22), "wood", "5a4a3a")
# Steam mains: over the north street, along the back of the bar, and from the workshop's boilers to the garage.
m.tube([(-8.2, -.2, -19.6), (-8.2, 6.6, -19.6), (8.2, 6.6, -19.6), (8.2, -.2, -19.6)], .3, "rust", "b0a090", 12, 1., flange=2.6, solid=True); m.tube([(-8.6, 5.9, -20.3), (8.6, 5.9, -20.3)], .15, "brass", BRONZE, 9, flange=2.2)
m.tube([(27.4, -.2, 13.), (27.4, 4.8, 13.), (27.4, 4.8, -20.), (27.4, -.2, -20.)], .24, "rust", "a89a8a", 10, 1., flange=3., solid=True); m.tube([(28.1, -.2, 12.), (28.1, 4.4, 12.), (28.1, 4.4, -19.), (28.1, -.2, -19.)], .13, "brass", BRONZE, 9, .8, flange=3.); [m.beam((27.7, -.1, z), (27.7, 4.3, z), .14, look="iron", color="6a5a4e", solid=True) for z in (4., -6., -14.)]
m.tube([(-24.4, 3.2, -3.6), (-27.6, 3.2, 0.), (-27.6, 3.2, 5.9)], .2, "rust", PLAIN, 10, 1., flange=2.4)
for x, y, z in ((-8.2, 6.9, -19.6), (3.4, 6.9, -19.6), (27.4, 5.1, -8.), (-27.6, 3.5, 2.)): m.note("smoke", move(x, y, z), size=.6)
for z in (8., -10.): valve(m, (27.05, 1.5, z), .2, turn(y=-90))
def vent(x, z, h=1.1): m.lathe((x, -.1, z), (0, 1, 0), [(.3, 0), (.3, .16), (.2, .2), (.2, h), (.32, h + .1), (.32, h + .14), (.05, h + .34)], "rust", "a08a78", 10); m.solid((x, h / 2, z), (.5, h, .5)); m.note("smoke", move(x, h + .5, z), size=.7) # Steam from below the streets.
for x, z in ((6.2, 30.6), (-6.4, 38.6), (-9.6, 23.6), (7.2, -17.), (-7., -33.), (32., 6.), (-36., 6.)): vent(x, z)
for x, z, a in ((-6.6, 26.4, 0), (6.6, 43.6, 180), (-6.8, 51.6, 0), (-7.4, -16.4, 0), (7.4, -33.4, 180), (32., -8., 180), (9.4, .6, 180), (-9.6, 11.6, 0)): lamp_post(m, x, z, a=a)
m = Model("overlook", 6); r = m.rnd # Where people go to look at the city they cannot enter.
for i in range(5): m.box((0, .12, i * .32 - .7), (9.6, .08, .29), "planks", "9a8468", along="x")
m.solid((0, .06, 0), (9.6, .2, 1.7)); m.rail((-4.8, .16, -.9), (4.8, .16, -.9)); m.box((-1.2, .62, .2), (2.2, .08, .5), "planks", "8a6a4a", solid=True, along="x"); [m.box((x, .38, .2), (.1, .44, .42), "wood") for x in (-2.1, -.3)]; m.lathe((2.6, .15, -.4), (0, 1, 0), [(.16, 0), (.05, .1), (.05, 1.2)], "iron", sides=10); m.cyl((2.6, 1.3, -.1), (2.5, 1.5, -.9), .09, "iron", "a8823e", .13, 12); m.prop("bottle", (-.6, .67, .2), color="6a8a5a"); m.prop("crate", (3.9, .16, .3), turn(y=18), "a08868", .8)
m.beam((-4.7, .1, .6), (-4.8, 3.2, .6), .1, color=OCHRE); m.lampshade((-4.4, 2.8, .6), .16, power=1.2, reach=7, drop=.25)

m = Model("heart", 7) # The great boiler that everyone feeds and everyone lives off. Every pipe in town begins or ends here.
m.lathe((0, -.2, 0), (0, 1, 0), [(2.6, 0), (2.6, .5), (2.35, .55), (.001, .56)], "brick", "a3968c", 20); m.solid((0, .15, 0), (4.4, .45, 4.4)); [m.box((math.cos(a) * 1.2, .75, math.sin(a) * 1.2), (.34, .9, .34), "iron", IRON, turn(y=-math.degrees(a))) for a in [i * TAU / 6 for i in range(6)]]
R = 1.55; m.lathe((0, .95, 0), (0, 1, 0), [(R * .5, 0), (R, .25), (R, 1.3), (R * 1.03, 1.32), (R * 1.03, 1.42), (R, 1.44), (R, 2.7), (R * 1.03, 2.72), (R * 1.03, 2.82), (R, 2.84), (R, 3.9), (R * .9, 4.25), (R * .6, 4.6), (.35, 4.75), (.35, 5.1), (.5, 5.14), (.5, 5.26), (.3, 5.3)], "plate", "7a6a5a", 26)
for h in (1.42 + .85, 2.82 + .85, 4.75): m.lathe((0, h, 0), (0, 1, 0), [(R * .98, 0), (R * 1.07, .01), (R * 1.07, .13), (R * .98, .14)], "iron", IRON, 26, False); [m.cyl((math.cos(a) * R * 1.05, h + .07, math.sin(a) * R * 1.05), (math.cos(a) * R * 1.1, h + .07, math.sin(a) * R * 1.1), .03, "brass", BRONZE, sides=5) for a in [i * TAU / 22 for i in range(22)]]
m.solid((0, 3, 0), (2.5, 5, 2.5)); m.tube([(0, 6., 0), (.1, 8.6, 0), (0, 10.4, .1)], .3, "rust", "9a8a7a", 11, flange=1.5); m.lathe((0, 10.3, .1), (0, 1, 0), [(.34, 0), (.5, .12), (.5, .2), (.08, .5)], "rust", sides=11); m.note("smoke", move(0, 10.9, .1), size=1.7); m.box((0, 7.35, 0), (1.1, .1, .1), "iron", IRON); m.box((0, 7.35, 0), (.1, .1, 1.1), "iron", IRON)
for q, (a, c) in enumerate(((25, AMBER), (145, AMBER), (265, AMBER))): # Three fire doors, so that three lanes are warm.
    with m.at(turn(y=a) @ move(0, 0, R)): plate(m, arch(.8, .85), -.25, .1, "iron", "5a544c", .03, move(0, 1.35, 0)); plate(m, arch(.5, .5), .05, .125, "glass", c, glow=1., t=move(0, 1.5, 0)); m.note("glows", move(0, 1.7, .4), color=c, size=1.9); dial(m, (0, 3.05, -.01), .24); dial(m, (.45, 3.2, -.08), .15); valve(m, (-.45, 3.05, .02), .17); m.lamp((0, 1.9, 1.1), "ff9a4a", 1.5, 8.)
for a, h in ((85, 3.2), (205, 2.6), (325, 3.6), (60, 2.2)): # Mains that dive under the street.
    with m.at(turn(y=a)): m.tube([(0, h, R - .15), (0, h, R + 1.), (0, -.3, R + 1.)], .16, "rust", "b0907a", 10, 1., flange=1.8); valve(m, (.24, 1.3, R + 1.), .16, turn(y=90)); m.box((.1, 1.3, R + 1.), (.24, .1, .1), "brass", BRONZE)
with m.at(turn(y=175)): m.box((0, .75, 2.1), (.7, 1., .5), "iron", "5a6a62", bevel=.05, solid=True); m.tube([(0, 1.2, 2.2), (0, 1.55, 2.2), (0, 1.55, 2.6), (0, 1.35, 2.62)], .055, "brass", BRASS, 8); m.prop("bucket", (0, .02, 2.85)); m.prop("bucket", (.7, .02, 3.)); m.prop("barrel", (-.9, .02, 2.95)); m.beam((.12, 1.25, 2.1), (.75, 1.75, 2.1), .05, look="iron", color=IRON)
for x, h, z, q, v in ((-.75, 5.45, 1.0, .5, .5), (.05, 5.75, 1.0, .34, -.75)): m.note("turns", move(x, h, z) @ turn(y=90), kind="gear", size=q / .5, speed=v); m.cyl((x, h, 0), (x, h, z + .1), .05, "iron", IRON, sides=8)
m.prop("scrap_small", (3.2, .02, -1.4)); m.prop("plank_heap", (-3., .02, 1.6), turn(y=40))
m = Model("gate", 8) # The way in: two leaning masts, and whatever was at hand hung between them.
for e in (-1, 1): m.beam((e * 6.2, -1.6, 0), (e * 5.7, 6.6, 0), .26, color=TIMBER, solid=True); m.beam((e * 7.6, -1.6, .3), (e * 5.85, 4.4, .14), .16, color=TIMBER); m.box((e * 5.98, 2., 0), (.36, .1, .36), "iron", IRON); m.lampshade((e * 5.2, 4.9, .2), .2, power=1.4 if e > 0 else 0, reach=9, drop=.4); m.beam((e * 5.8, 5.3, .15), (e * 5.0, 5.3, .2), .06, look="iron", color=IRON)
m.beam((-6.6, 6.1, .2), (6.6, 6.35, .2), .2, color=TIMBER); m.tube([(-5.8, 6.7, -.1), (5.8, 6.9, -.1)], .14, "rust", sides=9, flange=1.6)
for x, q, v in ((-1.1, .62, .4), (.02, .44, -.56), (.95, .5, .5)): m.note("turns", move(x, 6.05 + q * .2, .45) @ turn(y=90), kind="gear", size=q / .5, speed=v); m.cyl((x, 6.05 + q * .2, .1), (x, 6.05 + q * .2, .55), .05, "iron", IRON, sides=8)
for x, l, c in ((-4., 1.1, "8a5a4a"), (-2.9, .8, "7a8a7a"), (2.7, 1.2, "9a8a6a"), (3.8, .9, "7a4a3a")): m.sheet(lambda u, v: V((x + u * .85, 6.12 - v * l + math.sin(u * 5) * .03, .32 + math.sin(u * 7 + v * 3) * .05 * v)), 6, 5, "canvas", c, None, (.85, l))
export("street", SAVE)
