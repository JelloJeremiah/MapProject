from kit import *
clear(["E_", "X_", "chain", "carb", "side_", "oil", "peg", "kick", "stand", "gear_", "brake_", "coil"])
x = V((1, 0, 0)); C, G = (.085, .325), (-.125, .335); CY = .085
# ---------- crankcase and gearbox, split down the middle
core = hull([(*C, .098), (*G, .088), (-.17, .30, .06)], 128)
for s in (-1, 1): cover("E_case", core, 0, [(0, 0), (.004, 0), (.0042, .006), (.07, .008), (.082, .016), (.085, .03)], "alloy", s)
cover("E_case_neck", rounded([(.0, .37), (.17, .37), (.165, .45), (.005, .45)], .02), -.088, [(0, .01), (.006, .001), (.17, .001), (.176, .01)], "alloy")
cover("E_box_top", hull([(-.09, .40, .035), (-.17, .39, .03)]), -.06, [(0, .008), (.006, 0), (.114, 0), (.12, .008)], "alloy")
fin("E_sump", (0, .07), .055, .07, .02, .205, .235, "alloy", .004)
for i in range(6): fin("E_sump_fin", (0, .07), .052, .003, .0028, .196, .21, "alloy") if False else box("E_sump_fin", (0, .02 + i * .02, .205), (.09, .005, .02), "alloy", .0015)
# right: polished timing cover, points cap, outer gearbox cover
t = hull([(C[0] + .015, C[1], .070), (.03, .415, .034), (.0, .315, .045)], 128)
cover("E_timing", t, .08, [(0, 0), (.012, 0), (.022, .004), (.028, .012), (.031, .022), (.0315, .028)], "polished")
lathe("E_points", [(.040, 0), (.040, .004), (.036, .0085), (.02, .0105), (0, .011)], (.110, C[0] + .025, C[1] - .002), x, "chrome", 80)
for a in (0, pi): cyl("E_points_screw", (.118, C[0] + .025 + .029 * math.cos(a), C[1] - .002 + .029 * math.sin(a)), (.1215, C[0] + .025 + .029 * math.cos(a), C[1] - .002 + .029 * math.sin(a)), .004, "brass", sides=16, bevel=.0005)
g = hull([(-.105, .335, .062), (-.185, .325, .055), (-.15, .395, .035)], 128)
cover("E_box_cover", g, .08, [(0, 0), (.010, 0), (.020, .004), (.026, .012), (.028, .026)], "polished")
def screws(line, X, n, s, h=.011, inset=.008):
    L = len(line); cy, cz = sum(p[0] for p in line) / L, sum(p[1] for p in line) / L
    for i in range(n):
        y, z = line[int(i * L / n)]; d = V((0, y - cy, z - cz)).normalized() * inset; cyl("E_screw", (X, y - d.y, z - d.z), (X + s * h, y - d.y, z - d.z), .0042, "steel", sides=16, bevel=.0008)
screws(t, .097, 8, 1); screws(g, .097, 7, 1)
# left: long primary chaincase with a domed clutch end
p = hull([(C[0] + .01, C[1], .072), (-.12, .335, .094)], 128)
cover("E_primary", p, -.08, [(0, 0), (.022, 0), (.036, .004), (.046, .012), (.051, .024), (.053, .042)], "polished", -1)
lathe("E_clutch_dome", [(.066, 0), (.062, .007), (.045, .012), (.02, .0145), (0, .015)], (-.128, -.12, .335), -x, "polished", 96); lathe("E_alt_dome", [(.045, 0), (.041, .005), (.02, .009), (0, .0095)], (-.129, C[0] + .01, C[1]), -x, "polished", 80)
screws(p, -.110, 11, -1, .015); cyl("E_filler", (-.13, -.045, .372), (-.139, -.045, .372), .012, "brass", sides=6)
# ---------- twin cylinders, black iron below and alloy head above
fin("E_base", (0, CY), .098, .074, .02, .448, .458, "black", .0015)
for s in (-1, 1): cyl("E_barrel", (s * .049, CY, .45), (s * .049, CY, .553), .047, "black", sides=64)
for i in range(7): z = .467 + i * .0118; fin("E_fin", (0, CY), .112 + (.003 if i > 2 else 0), .087, .036, z, z + .0026, "black", .0007)
fin("E_gasket", (0, CY), .1, .078, .03, .5985, .601, "brass", .0003); fin("E_head_core", (0, CY), .088, .066, .028, .60, .672, "alloy", .004)
for i in range(6): z = .604 + i * .0112; fin("E_head_fin", (0, CY), .113 - .0025 * max(0, i - 2), .088 - .002 * max(0, i - 2), .034, z, z + .003, "alloy", .0008)
for s in (-1, 1):   # the two rocker boxes run across, with finned caps
    y = CY + s * .047; lathe("E_rocker", [(.012, -.101), (.021, -.1), (.023, -.094), (.023, .094), (.021, .1), (.012, .101)], (0, y, .690), x, "polished", 48)
    fin("E_rocker_foot", (0, y), .09, .02, .008, .665, .69, "alloy", .002)
    for u in (-1, 1): cyl("E_rocker_cap", (u * .049, y, .705), (u * .049, y, .719), .0165, "chrome", sides=6, bevel=.002); cyl("E_rocker_nut", (u * .101, y, .69), (u * .107, y, .69), .009, "steel", sides=6)
    pipe("E_oil_feed", [(s * .02 - .02, y, .712), (0, y, .722), (.0, CY, .73)], .0025, "brass", .008, 10)
    lathe("E_pushrod_tube", [(.0135, 0), (.0135, .012), (.0105, .016), (.0105, .138), (.013, .142), (.013, .155)], (0, CY + s * .098, .452), (0, 0, 1), "chrome", 40)
    for u in (-1, 1): cyl("E_stud", (u * .088, CY + s * .055, .672), (u * .088, CY + s * .055, .686), .007, "steel", sides=6)
    # spark plugs with caps and leads
    a = V((s * .092, CY, .648)); d = V((s * .8, .1, .6)).normalized(); cyl("E_plug", a, a + d * .03, .0055, "cream", sides=20); cyl("E_plug_cap", a + d * .022, a + d * .055, .0095, "rubber", r2=.0075, sides=24)
    cable("E_lead", [a + d * .055, a + d * .085, (s * .1, .02, .745), (s * .03, -.06, .77)], .0035)
cyl("coil", (-.03, -.03, .77), (-.03, -.13, .765), .018, "black"); cyl("coil2", (.03, -.03, .77), (.03, -.13, .765), .018, "black")
# ---------- carburettors and air filters
for s in (-1, 1):
    X = s * .05; cyl("carb_stub", (X, .02, .637), (X, -.028, .637), .0175, "alloy", sides=40); lathe("carb_flange", [(.026, 0), (.026, .006)], (X, -.02, .637), (0, -1, 0), "alloy", 40, .001)
    cyl("carb_body", (X, -.026, .637), (X, -.088, .637), .021, "alloy", sides=48, bevel=.002); cyl("carb_slide", (X, -.056, .63), (X, -.056, .694), .0165, "alloy", sides=40); cyl("carb_top", (X, -.056, .692), (X, -.056, .703), .0185, "brass", sides=32)
    cyl("carb_bowl", (X, -.056, .578), (X, -.056, .622), .0195, "alloy", sides=40, bevel=.003); cyl("carb_nut", (X, -.056, .570), (X, -.056, .580), .008, "brass", sides=6); cable("carb_cable", [(X, -.056, .70), (X, -.05, .74), (X * .5, .05, .77)], .003)
    lathe("carb_filter_end", [(0, .0), (.036, 0), (.040, .003), (.040, .007), (.034, .008)], (X * 1.08, -.128, .637), (0, -1, 0), "chrome", 64); lathe("carb_filter_in", [(.02, 0), (.040, .0), (.040, .005), (.02, .005)], (X * 1.08, -.088, .637), (0, -1, 0), "chrome", 64)
    bm = bmesh.new(); N = 44; rr = []
    for i in range(N * 2): a = i * pi / N; r = .0385 if i % 2 else .0335; rr.append((r * math.cos(a), r * math.sin(a)))
    skin(bm, [[(X * 1.08 + a, y, .637 + b) for a, b in rr] for y in (-.092, -.129)]); put("carb_filter", bm, "canvas", angle=20)
    cable("carb_fuel", [(X, -.075, .60), (X * 1.5, -.10, .66), (X * 1.3, -.06, .74), (X * .7, -.02, .792)], .0036, "rubber")
# the whole engine is a little bigger, to fill the frame
grow = Matrix.Translation((0, .085, .21)) @ Matrix.Diagonal((1.06, 1.1, 1.1, 1)) @ Matrix.Translation((0, -.085, -.21))
def enlarge(names):
    for o in coll().objects:
        if o.name.startswith(names): o.data.transform(grow)
for o in coll().objects:   # short cylinders: the head and everything on it comes down to meet them
    if o.name.startswith("carb") or o.name.startswith("E_") and min(v.co.z for v in o.data.vertices) > .595: o.data.transform(Matrix.Translation((0, 0, -.0472)))
enlarge(("E_", "carb"))
# ---------- exhausts, one each side
for s in (-1, 1):
    a = grow @ V((s * .052, .15, .5808)); lathe("X_collar", [(.022, 0), (.03, .002), (.03, .016), (.0225, .018)], a + V((0, .012, 0)), (s * .25, 1, 0), "alloy", 48, .001)
    for i in range(4): lathe("X_collar_fin", [(.028, 0), (.034, .0008), (.034, .0022), (.028, .003)], a + V((s * .0037 * i / 3, .014 + i * .0042, 0)), (s * .25, 1, 0), "alloy", 48)
    pipe("X_header", [a, (s * .076, .232, .618), (s * .140, .232, .44), (s * .155, .212, .222), (s * .160, .06, .198), (s * .183, -.18, .205), (s * .187, -.27, .211)], .0198, "exhaust", .085, 40)
    M = V((s * .186, -.24, .209)); d = V((s * .012, -.52, .035)).normalized()
    lathe("X_muffler", [(.0205, 0), (.0225, .002), (.0225, .03), (.03, .06), (.0385, .10), (.041, .14), (.041, .36), (.038, .40), (.028, .445), (.022, .455), (.022, .52), (.0195, .5205), (.0195, .44)], M, d, "exhaust", 72); lathe("X_inside", [(.0194, .46), (0, .461)], M, d, "black", 32)
    lathe("X_clamp", [(.0235, .006), (.0255, .007), (.0255, .02), (.0235, .021)], M, d, "steel", 48); cyl("X_clamp_bolt", M + d * .013 + V((-.012, 0, -.03)), M + d * .013 + V((.014, 0, -.03)), .004, "steel", sides=12)
    outline("X_hanger", [(-.452, .245), (-.482, .245), (-.436, .368), (-.410, .358)], s * .131, s * .137, "frame", .001, 2, .008); bolt("X_hanger_bolt", (s * .137, -.4235, .352), (s, 0, 0), .007)
# ---------- oil tank and side panel
sp = even(rounded([(-.218, .752), (-.525, .764), (-.505, .655), (-.445, .53), (-.36, .478), (-.272, .488), (-.236, .60)], .045), 140)
for s in (-1, 1):
    cover("side_panel", sp, s * .062, [(0, .004), (.004, 0), (.046, 0), (.058, .004), (.065, .012), (.0665, .018)], "cream", s); bolt("side_bolt", (s * .131, -.255, .71), (s, 0, 0), .0075, "chrome"); bolt("side_bolt2", (s * .131, -.44, .60), (s, 0, 0), .0075, "chrome")
cyl("oil_cap", (.09, -.30, .752), (.10, -.30, .782), .019, "chrome", sides=40, bevel=.003)
for i in (0, 1): cable("oil_line", [(.085, -.29 - i * .03, .447), (.075, -.27 - i * .03, .42), (.06, -.225 - i * .01, .40 - i * .03), (.05, -.18, .37 - i * .04)], .0055)
for i in range(5): outline("side_louvre", [(-.31 - i * .024, .60), (-.318 - i * .024, .60), (-.325 - i * .024, .685), (-.317 - i * .024, .685)], -.1295, -.1335, "black", .0008, 2, .003)
# ---------- final chain
P1, r1, P2, r2, XC = V((-.0845, -.125, .335)), .040, V((-.0845, RA.y, RA.z)), .1115, -.0845
D = (P1 - P2); dist = D.length; u = D.normalized(); w = V((0, -u.z, u.y)); b = math.acos((r2 - r1) / dist); path = []
base = math.atan2(u.z, u.y)
for i in range(61): a = base + b + (tau - 2 * b) * i / 60; path.append(P2 + V((0, math.cos(a), math.sin(a))) * r2)
for i in range(31): a = base - b + 2 * b * i / 30; path.append(P1 + V((0, math.cos(a), math.sin(a))) * r1)
pts = even([(p.y, p.z) for p in path], 2 * round(sum((path[i] - path[i - 1]).length for i in range(len(path))) / .0159 / 2)); n = len(pts); bm = bmesh.new()
def link(a, b, X, th):
    a, b = V((0, *a)), V((0, *b)); d = (b - a).normalized(); q = V((0, -d.z, d.y)); L = (b - a).length; sec = []
    for i in range(24):
        t = i * tau / 24; c = b if math.cos(t) > 0 else a; sec.append(c + d * math.cos(t) * .0066 + q * math.sin(t) * (.0066 if abs(math.cos(t)) > .3 else .0056))
    skin(bm, [[(X + k, p.y, p.z) for p in sec] for k in (0, th)])
for i in range(n):
    o = .0062 if i % 2 else .0044
    for s in (-1, 1): link(pts[i], pts[(i + 1) % n], XC + s * o - .0007, .0014)
put("chain", bm, "chainsteel", angle=40)
for y, z in pts: cyl("chain_pin", (XC - .0078, y, z), (XC + .0078, y, z), .0034, "chainsteel", sides=12, bevel=0)
outline("chain_guard", [(-.30, .452), (-.62, .482), (-.80, .468), (-.80, .455), (-.62, .467), (-.30, .437)], -.108, -.066, "black", .003, 2, .01)
# ---------- things for feet
for s in (-1, 1):
    pipe("peg_arm", [(s * .115, -.245, .175), (s * .15, -.235, .255), (s * .165, -.232, .262)], .010, "frame", .03); cyl("peg_core", (s * .155, -.232, .262), (s * .262, -.232, .266), .0085, "steel")
    prof = [(.0095, 0), (.0165, .001)]
    for i in range(9): prof += [(.0175, .004 + i * .0095), (.0175, .009 + i * .0095), (.0152, .0102 + i * .0095), (.0152, .0125 + i * .0095)]
    lathe("peg_rubber", prof + [(.0185, .092), (.0185, .097), (.01, .098)], (s * .163, -.232, .2622), (s, 0, .04), "rubber", 40, angle=50)
cyl("kick_shaft", (.10, -.185, .345), (.15, -.185, .345), .0095, "steel"); cyl("kick_boss", (.128, -.185, .345), (.150, -.185, .345), .016, "chrome")
sweep("kick_arm", curve_path([(.140, -.185, .345), (.146, -.215, .43), (.153, -.262, .515), (.156, -.285, .545)]), lambda t: .0105 - .003 * t, "chrome", 20)
prof = [(.008, 0), (.0135, .001)]
for i in range(8): prof += [(.0145, .004 + i * .0095), (.0145, .0085 + i * .0095), (.0125, .0098 + i * .0095), (.0125, .0122 + i * .0095)]
cyl("kick_core", (.15, -.285, .545), (.245, -.292, .55), .007, "steel"); lathe("kick_rubber", prof + [(.0145, .083), (.008, .084)], (.162, -.286, .5455), (1, -.07, .05), "rubber", 40, angle=50)
sweep("gear_lever", curve_path([(.114, -.12, .292), (.128, -.09, .288), (.15, -.02, .278), (.158, .055, .284)]), .0068, "chrome", 18); lathe("gear_rubber", [(.006, 0), (.0115, .001), (.0125, .02), (.0115, .044), (.006, .045)], (.155, .055, .284), x, "rubber", 32); cyl("gear_boss", (.108, -.12, .292), (.126, -.12, .292), .013, "chrome")
sweep("brake_lever", curve_path([(-.125, -.27, .235), (-.158, -.21, .222), (-.168, -.09, .232), (-.168, .005, .262)]), .0075, "chrome", 18); outline("brake_pad", [(-.02, .262), (.035, .278), (.033, .288), (-.022, .272)], -.205, -.150, "rubber", .003, 3, .005); cyl("brake_rod", (-.125, -.285, .245), (-.128, -.66, .27), .0035, "steel", sides=14)
enlarge(("kick", "gear_"))
# side stand, down
pipe("stand_leg", [(-.105, .03, .165), (-.135, .04, .14), (-.262, .075, .046)], .0098, "frame", .03); outline("stand_foot", [(.045, .034), (.11, .034), (.11, .043), (.045, .043)], -.292, -.245, "frame", .002, 2, .01)
q = basis((-.09, .02, -.06)); sweep("stand_spring", [V((-.118, .008, .16)) + q @ V((.0055 * math.cos(k * tau / 14), .0055 * math.sin(k * tau / 14), k / (14 * 16) * .085)) for k in range(14 * 16 + 1)], .0012, "steel", 6)
result["objects"] = len(coll().objects)
