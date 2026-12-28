from kit import *
for o in list(bpy.data.objects):
    if o.name in ("Cube", "Light", "Camera"): bpy.data.objects.remove(o)
clear([""])

# ---------- wheels
def wheel(P, A, R, w, drum):
    x = V((1, 0, 0)); b = R - .335
    pr = [(.232, -.030), (.236, -.040), (.250, -.047), (.272, -.052), (.296, -.052), (.314, -.045), (.326, -.032), (.3315, -.016), (.3325, 0)]
    pr = [(r + b * (r - .23) / .1, h * w / .104) for r, h in pr]; full = pr + [(r, -h) for r, h in reversed(pr[:-1])] + [(.226, .024 * w / .104), (.226, -.024 * w / .104)]
    lathe(P + "tire", full, A, x, "tire", 128, loop=True)
    for h in (.0495, -.0495):   # raised lines on the sidewall
        lathe(P + "tire_line", [(.262, h * w / .104), (.262, h * 1.03 * w / .104), (.266, h * 1.04 * w / .104), (.268, h * w / .104)], A, x, "tire", 128, loop=True)
    bm = bmesh.new(); N = 58   # tread: five staggered rows of blocks
    for row, (h, dr, bw, tilt) in enumerate(((-.040, -.0165, .015, .5), (-.021, -.0035, .015, -.25), (0, 0, .017, .12), (.021, -.0035, .015, .25), (.040, -.0165, .015, -.5))):
        for i in range(N):
            a = (i + (.5 if row % 2 else 0)) * tau / N; lean = (0, -.27, -.9)[abs(row - 2)] * (1 if h < 0 else -1)
            q = Matrix.Rotation(a, 3, "X") @ Matrix.Rotation(lean, 3, "Y") @ Matrix.Rotation(tilt, 3, "Z")
            c = V(A) + Matrix.Rotation(a, 3, "X") @ V((h * w / .104, 0, .3325 + b + dr)); s = V((bw * w / .104, .0265 if row in (1, 2, 3) else .022, .011))
            vs = [bm.verts.new(c + q @ V((sx * s.x / 2 * k, sy * s.y / 2 * k, sz * s.z / 2))) for sz, k in ((-1, 1), (1, .86)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            for f in ((0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)): bm.faces.new([vs[k] for k in f])
    put(P + "tread", bm, "tire", .0012, 2)
    k = w / .104   # chrome rim with a proper well and rolled lips
    rim = [(.240, -.038), (.243, -.041), (.240, -.0435), (.234, -.041), (.231, -.034), (.224, -.026), (.214, -.018), (.212, 0)]
    rim = rim + [(r, -h) for r, h in reversed(rim[:-1])] + [(.236, .032), (.220, .016), (.2165, 0), (.220, -.016), (.236, -.032)]
    lathe(P + "rim", [(r, h * k) for r, h in rim], A, x, "chrome", 128, loop=True)
    hub = .088 if drum else .058   # spokes cross in pairs
    for s in (-1, 1):
        fl = hub if (s > 0) == drum or not drum else .05
        for i in range(20):
            d = 1 if i % 2 else -1; a0 = i * tau / 20 + (.05 if s > 0 else .2); a1 = a0 + d * (.42 if fl > .07 else .62)
            p = A + V((s * (.031 if i % 2 else .037), math.cos(a0) * fl, math.sin(a0) * fl)); q = A + V((s * .008, math.cos(a1) * .2145, math.sin(a1) * .2145))
            cyl(P + "spoke", p, q, .00165, "steel", sides=8, bevel=0); n = (p - q).normalized(); cyl(P + "nipple", q - n * .002, q + n * .014, .0031, "brass", sides=8, bevel=0)
wheel("FW_", FA, .335, .098, True); wheel("RW_", RA, .33, .116, False)
x = V((1, 0, 0))
# front: big finned drum on the right with its brake plate
lathe("FW_hub", [(.03, -.05), (.05, -.046), (.052, -.036), (.034, -.03), (.034, .0), (.07, .006), (.092, .012), (.098, .016), (.098, .046), (.094, .05), (.02, .05)], FA, x, "alloy", 96, .001)
for i in range(4): lathe("FW_fin", [(.096, .018 + i * .0075), (.106, .0185 + i * .0075), (.106, .021 + i * .0075), (.096, .0215 + i * .0075)], FA, x, "alloy", 96, loop=True)
lathe("F_plate", [(.0, .046), (.09, .05), (.0915, .055), (.086, .060), (.06, .064), (.045, .068), (.03, .078), (.0, .079)], FA, x, "alloy", 96, .0008)
for i in range(3): outline("F_vent", [(FA.y + .035 + i * .012, FA.z + .028 - i * .004), (FA.y + .043 + i * .012, FA.z + .026 - i * .004), (FA.y + .043 + i * .012, FA.z + .052 - i * .008), (FA.y + .035 + i * .012, FA.z + .056 - i * .008)], .058, .0645, "black", .0008, 2, .003)
cyl("F_cam", FA + V((.058, -.045, .035)), FA + V((.082, -.045, .035)), .010, "steel"); outline("F_cam_arm", [(FA.y - .052, FA.z + .03), (FA.y - .036, FA.z + .03), (FA.y - .045, FA.z + .092), (FA.y - .056, FA.z + .09)], .076, .083, "steel", .0015, 2, .006)
# rear: smaller drum, sprocket on the left
lathe("RW_hub", [(.02, -.058), (.062, -.055), (.064, -.045), (.036, -.04), (.034, 0), (.036, .04), (.062, .044), (.066, .05), (.03, .056), (.02, .07)], RA, x, "alloy", 80, .001)
bm = bmesh.new(); T = 47; ring = []
for i in range(T * 6):
    f = (i % 6) / 6; r = .1165 if f in (0, 1 / 6) else .1135 if f in (2 / 6, 5 / 6) else .1075; a = i * tau / (T * 6); ring.append((r, a))
skin(bm, [[RA + V((h, r * math.cos(a), r * math.sin(a))) for r, a in ring] for h in (-.088, -.081)]); put("RW_sprocket", bm, "steel", .0005, 1, 30)
lathe("RW_carrier", [(.092, -.0805), (.092, -.076), (.055, -.055), (.03, -.055), (.03, -.095), (.045, -.092), (.090, -.092), (.092, -.0905)], RA, x, "steel", 64, loop=True)
for i in range(6): a = i * tau / 6; bolt("RW_bolt", RA + V((-.092, .072 * math.cos(a), .072 * math.sin(a))), -x)

# ---------- frame
B = "frame"; r = .0145
st = lambda t: fork(t, 0, -.055)
cyl("head_tube", st(.455), st(.60), .026, B, sides=48, bevel=.002)
for t in (.452, .598): cyl("head_cup", st(t), st(t + .008), .0295, "steel", sides=48)
pipe("top_tube", [st(.56), (0, .10, .825), (0, -.19, .775)], .0185, B, .12); pipe("down_tube", [st(.47), (0, .292, .40), (0, .275, .30)], .0175, B, .1)
for s in (-1, 1):
    pipe("cradle", [(0, .283, .345), (s * .105, .252, .205), (s * .115, .15, .163), (s * .115, -.26, .163), (s * .118, -.40, .265), (s * .118, -.553, .755)], r, B, .07)
    pipe("seat_rail", [(0, -.05, .795), (s * .08, -.17, .789), (s * .098, -.32, .79), (s * .1, -.72, .80)], r * .9, B, .08)
    pipe("seat_post", [(s * .04, -.165, .775), (s * .098, -.255, .55), (s * .108, -.285, .165)], r, B, .06)
    P = V((s * .092, -.285, .335)); pipe("swing_arm", [P, (s * .1, -.5, .33), (s * .1, RA.y + .03, RA.z)], .0165, B, .05)
    outline("swing_end", [(RA.y + .06, RA.z + .018), (RA.y - .035, RA.z + .024), (RA.y - .045, RA.z - .022), (RA.y + .06, RA.z - .018)], s * .096, s * .105, B, .002, 2, .012)
    cyl("axle_nut", (s * .105, RA.y, RA.z), (s * .121, RA.y, RA.z), .013, "steel", sides=6); cyl("axle_end", (s * .12, RA.y, RA.z), (s * .129, RA.y, RA.z), .0075, "steel", sides=20)
    # shock absorbers: open spring over a chrome body
    a, b = V((s * .127, -.655, .375)), V((s * .127, -.565, .735)); d = (b - a).normalized(); L = (b - a).length; at = lambda t: a + d * (t * L)
    for t in (0, 1): cyl("shock_eye", at(t) + V((-.014, 0, 0)), at(t) + V((.014, 0, 0)), .0155, "black"); bolt("shock_bolt", at(t) + V((s * .014, 0, 0)), (s, 0, 0), .0075)
    cyl("shock_body", at(.04), at(.5), .016, "black", sides=40); cyl("shock_rod", at(.45), at(.95), .0065, "chrome"); lathe("shock_seat", [(.016, 0), (.028, .002), (.028, .008), (.02, .012)], at(.2), d, "chrome", 48)
    lathe("shock_cap", [(.029, 0), (.029, .035), (.024, .05), (.012, .054)], at(.80), d, "chrome", 48, .001)
    q = basis(d); turns = 11; sweep("shock_spring", [at(.225) + q @ V((.0225 * math.cos(k * tau / 28), .0225 * math.sin(k * tau / 28), k / (28 * turns) * L * .60)) for k in range(28 * turns + 1)], .0037, "chrome", 10)
cyl("pivot", (-.115, -.285, .335), (.115, -.285, .335), .019, B); cyl("cross1", (-.115, -.553, .755), (.115, -.553, .755), .011, B); cyl("cross2", (-.115, -.2, .163), (.115, -.2, .163), .011, B)

# ---------- forks
for s in (-1, 1):
    X = s * .092
    sl = [(.0, -.03), (.016, -.03), (.021, -.02), (.021, .02), (.0235, .035), (.0245, .20), (.027, .205), (.0275, .225), (.026, .235)]
    lathe("F_slider", sl, fork(0, X), UP, "frame", 48, .001); lathe("F_collar", [(.0265, .205), (.0295, .208), (.0295, .238), (.027, .242)], fork(0, X), UP, "chrome", 48)
    g = [(.0265, .24)]
    for i in range(12): h = .243 + i * .0132; big = .0365 - .0045 * i / 12; g += [(big - .0085, h), (big, h + .0045), (big, h + .007), (big - .0085, h + .0115)]
    lathe("F_gaiter", g + [(.026, .405)], fork(0, X), UP, "rubber", 56, angle=80); lathe("F_shroud", [(.0265, .40), (.0265, .63), (.021, .64)], fork(0, X), UP, "frame", 48, .001)
    cyl("F_cap", fork(.655, X), fork(.672, X), .0165, "chrome", sides=6); cyl("F_axle_clamp", fork(-.006, X - .016) , fork(-.006, X + .016), .019, "frame")
    cyl("F_axle_nut", FA + V((s * .108, 0, 0)), FA + V((s * .121, 0, 0)), .0125, "steel", sides=6)
cyl("F_axle", FA + V((-.112, 0, 0)), FA + V((.112, 0, 0)), .0085, "steel")
def yoke(n, t, h, m):
    o = [V((x, y, 0)) for x, y in ((-.122, -.012), (-.115, .025), (-.06, .03), (0, .018), (.06, .03), (.115, .025), (.122, -.012), (.1, -.032), (.04, -.082), (-.04, -.082), (-.1, -.032))]
    bm = bmesh.new(); q = Matrix((V((1, 0, 0)), FWD, UP)).transposed(); path = smooth_path(o + [o[0], o[1]], .018, 5)[8:-1]
    skin(bm, [[fork(t) + q @ (p + V((0, 0, z))) for p in path] for z in (0, h)]); put(n, bm, m, .004, 3)
yoke("F_yoke_low", .425, .03, "frame"); yoke("F_yoke_top", .625, .03, "alloy"); cyl("F_stem_nut", st(.655), st(.675), .019, "chrome", sides=6)

# ---------- tank, seat and mudguards
body("tank", [(.372, .02, .915, .885), (.368, .058, .945, .855), (.352, .088, .969, .831), (.315, .113, .989, .811), (.25, .130, 1.003, .80), (.16, .134, 1.004, .795), (.06, .124, .992, .793), (-.03, .107, .969, .793), (-.10, .088, .941, .796), (-.145, .074, .917, .803), (-.165, .054, .899, .816), (-.17, .02, .876, .84)], "paint", 110, 96, 2.55, .2)
rib = lambda u, y: -.0045 * (1 - abs(math.sin((y + .22) * pi / .034)) ** .5) * (1 if -.70 < y < -.22 and abs(u) < .72 else 0)
body("seat", [(-.158, .03, .862, .835), (-.163, .062, .879, .818), (-.185, .08, .888, .808), (-.27, .098, .889, .805), (-.40, .114, .887, .803), (-.50, .121, .893, .804), (-.57, .123, .915, .806), (-.63, .121, .933, .81), (-.70, .113, .938, .818), (-.745, .097, .928, .828), (-.768, .068, .908, .843), (-.775, .025, .885, .86)], "leather", 260, 72, 3.0, .06, ripple=rib)
edge = [(-.18, .079), (-.27, .099), (-.40, .115), (-.50, .1215), (-.60, .122), (-.70, .1135), (-.75, .093)]
zb = lambda y: .815 + max(0, -y - .55) * .10
sweep("seat_trim", curve_path([(w, y, zb(y)) for y, w in edge] + [(.045, -.781, .845), (-.045, -.781, .845)] + [(-w, y, zb(y)) for y, w in reversed(edge)], 8), .0042, "chrome", 12)
def guard(n, A, R, a0, a1, hw, m):
    """A thin rounded mudguard with rolled edges."""
    sec = [(hw * math.sin(t), -.034 * (1 - math.cos(t)) / (1 - math.cos(1.35)) ) for t in [(-1.35 + 2.7 * i / 16) for i in range(17)]]; sec = [(x / math.sin(1.35), z) for x, z in sec]
    lip = [(sec[0][0] - .003, sec[0][1] - .003)] + sec + [(sec[-1][0] + .003, sec[-1][1] - .003)]; loop = lip + [(x * .965, z - .0028) for x, z in reversed(lip)]
    bm = bmesh.new(); N = 90; rings = []
    for i in range(N + 1):
        a = math.radians(a0 + (a1 - a0) * i / N); k = min(1, .35 + min(i, N - i) / 5) ; rings.append([A + V((x * (k ** .4), math.cos(a) * (R + z), math.sin(a) * (R + z))) for x, z in loop])
    skin(bm, rings); put(n, bm, m, angle=50)
guard("F_guard", FA, .372, 38, 176, .062, "paint"); guard("guard_rear", RA, .385, 62, 197, .078, "paint")
for s in (-1, 1):
    lug = fork(.212, s * .092); edge = lambda deg, t, out=0: FA + V((s * (.062 * math.sin(t) / math.sin(1.35) + out), *(V((math.cos(math.radians(deg)), math.sin(math.radians(deg)))) * (.375 - .034 * (1 - math.cos(t)) / (1 - math.cos(1.35))))))
    pipe("F_stay", [lug + FWD * .02, lug + FWD * .05 + V((-s * .004, 0, .03)), edge(84, 1.35, .012), edge(82, 1.3)] + [edge(80, k) for k in (1.1, .85, .6, .3, 0)], .0048, "chrome", .03, 14)
    pipe("F_stay_low", [fork(.03, s * .096) - FWD * .02, edge(168, 1.35, .008), edge(168, 1.1)], .0045, "chrome", .02, 14)
result["objects"] = len(coll().objects)
