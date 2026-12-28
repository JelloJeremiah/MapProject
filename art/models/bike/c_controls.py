from kit import *
clear(["F_head", "F_g_", "F_bar", "F_ctl", "F_horn", "F_mirror", "tank_", "tail_", "bag_", "rail_", "guard_stay"])
x = V((1, 0, 0)); tank = bpy.data.objects["tank"]; bpy.context.view_layer.update()
# ---------- headlamp
H = fork(.535, 0, .118); ax = V((0, 1, .02)).normalized()
lathe("F_head_bucket", [(0, -.112), (.03, -.109), (.056, -.095), (.076, -.068), (.086, -.035), (.089, 0), (.086, .001), (.083, -.02)], H, ax, "paint", 96, caps=False)
lathe("F_head_rim", [(.0885, -.004), (.0935, -.002), (.0955, .006), (.094, .014), (.088, .0195), (.0815, .0195), (.081, .012)], H, ax, "chrome", 96, loop=True)
lathe("F_head_mirror", [(.082, .012), (.07, -.015), (.045, -.036), (.014, -.044), (.0005, -.045)], H, ax, "mirror", 96, caps=False); lathe("F_head_bulb", [(.007, -.044), (.007, -.022), (.009, -.014), (.006, -.006), (0, -.004)], H, ax, "glass", 24)
bm = bmesh.new(); q = basis(ax); rings = []   # fluted glass
for i in range(25):
    r = .0815 * i / 24 + .0002; ring = []
    for j in range(144):
        a = j * tau / 144; X, Y = r * math.cos(a), r * math.sin(a); f = .0009 * math.cos(X * tau / .009) * min(1, (24 - i) / 4) * (1 if abs((q @ V((X, Y, 0))).z) < .052 else .2)
        ring.append(H + q @ V((X, Y, .034 - .021 * (r / .0815) ** 2 + f)))
    rings.append(ring)
skin(bm, rings, caps=False); put("F_head_glass", bm, "glass", angle=80)
for s in (-1, 1):
    e = H + V((s * .088, -.008, 0)); outline("F_head_ear", [(e.y - .125, e.z + .03), (e.y - .09, e.z + .035), (e.y + .012, e.z + .014), (e.y + .012, e.z - .014), (e.y - .09, e.z - .045), (e.y - .125, e.z - .04)], s * .0925, s * .097, "frame", .0015, 2, .012); bolt("F_head_bolt", (s * .097, e.y, e.z), (s, 0, 0), .009, "chrome")
# ---------- horn under the lamp
h = fork(.405, 0, .075); lathe("F_horn", [(.0, -.03), (.02, -.028), (.034, -.014), (.041, -.01), (.043, 0), (.041, .006), (.036, .007), (.034, .002), (0, .001)], h, (0, 1, .1), "black", 64); lathe("F_horn_ring", [(.034, .003), (.036, .009), (.0385, .003)], h, (0, 1, .1), "chrome", 64, loop=True)
for i in range(6): r = .006 + i * .0052; lathe("F_horn_grille", [(r, .002), (r + .0012, .0065), (r + .0026, .002)], h, (0, 1, .1), "chrome", 48, loop=True)
# ---------- two clocks
tilt = V((0, -.62, .78)).normalized()
for s in (-1, 1):
    c = fork(.688, s * .046, .048); lathe("F_g_body", [(0, -.052), (.024, -.05), (.033, -.04), (.036, -.01), (.036, .002)], c, tilt, "black", 72); lathe("F_g_ring", [(.036, .0), (.0395, .002), (.0395, .010), (.035, .013), (.033, .010)], c, tilt, "chrome", 72, loop=True)
    lathe("F_g_face", [(.0345, .004), (0, .0041)], c, tilt, "dial", 64); q = basis(tilt)
    for i in range(25):
        a = math.radians(-40 - i * 260 / 24 + 270 - 5); L = .007 if i % 4 == 0 else .004; p0, p1 = (c + q @ V((r * math.cos(a), r * math.sin(a), .0046)) for r in (.0325, .0325 - L)); cyl("F_g_tick", p0, p1, .0006 if i % 4 else .0009, "cream", sides=6, bevel=0)
    a = math.radians(230 if s < 0 else 215); cyl("F_g_needle", c + q @ V((-.006 * math.cos(a), -.006 * math.sin(a), .0066)), c + q @ V((.027 * math.cos(a), .027 * math.sin(a), .0066)), .0011, "red", r2=.0004, sides=8, bevel=0); cyl("F_g_boss", c + tilt * .004, c + tilt * .0085, .004, "black", sides=24)
    lathe("F_g_glass", [(.0345, .0095), (.02, .0115), (.0003, .012)], c, tilt, "clear", 64, caps=False); pipe("F_g_stay", [c - tilt * .045, c - tilt * .062, fork(.65, s * .046, .0)], .005, "frame", .01, 14)
# ---------- handlebar
c = fork(.678, 0, -.028); bar = lambda s: [c, c + V((s * .055, 0, 0)), c + V((s * .145, -.012, .175)), c + V((s * .235, -.045, .195)), c + V((s * .395, -.155, .178))]
P = smooth_path([p for p in reversed(bar(-1))] + bar(1)[1:], .05, 12); sweep("F_bar", P, .0111, "chrome", 28)
for s in (-1, 1):
    box("F_bar_clamp", c + V((s * .036, 0, -.006)), (.024, .034, .036), "alloy", .006); 
    for k in (-1, 1): cyl("F_bar_bolt", c + V((s * .036, k * .0115, .008)), c + V((s * .036, k * .0115, .0165)), .0042, "steel", sides=6)
    e0, e1 = bar(s)[3], bar(s)[4]; d = (e1 - e0).normalized(); g = e1 - d * .118; prof = [(.0112, 0), (.021, .0005), (.0215, .004), (.0172, .006)]
    for i in range(15): prof += [(.0172, .0085 + i * .0072), (.0158, .0095 + i * .0072), (.0158, .0112 + i * .0072), (.0172, .0122 + i * .0072)]
    lathe("F_ctl_grip", prof + [(.0185, .119), (.0175, .125), (.0, .127)], g, d, "rubber", 48, angle=50)
    f = V((-d.y, d.x, 0)) * (1 if s > 0 else -1); f = f if f.y > 0 else -f; k = g - d * .024
    cyl("F_ctl_perch", k - d * .013, k + d * .013, .0165, "alloy", sides=40, bevel=.002); pv = k + f * .03; cyl("F_ctl_block", k + f * .008, pv + f * .006, .0085, "alloy", sides=24); cyl("F_ctl_pivot", pv + V((0, 0, -.0095)), pv + V((0, 0, .0095)), .007, "steel", sides=24)
    sweep("F_ctl_lever", curve_path([pv, pv + d * .035 + f * .016, pv + d * .09 + f * .017, pv + d * .15 + f * .012, pv + d * .168 + f * .012]), lambda t: .0048 + .0012 * math.sin(t * pi), "alloy", 18); bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=.0085, location=pv + d * .172 + f * .012); o = bpy.context.object; o.name = "F_ctl_ball"; [cc.objects.unlink(o) for cc in list(o.users_collection)]; coll().objects.link(o); o.data.materials.append(mat("alloy")); o.data.shade_smooth()
    lathe("F_ctl_ferrule", [(.0055, 0), (.0055, .014), (.0036, .02)], pv - d * .008, -d, "brass", 20)
    mid = c + V((s * .15, .06, .12))
    if s > 0: cable("F_ctl_cable", [pv - d * .024, mid + V((.03, .03, .03)), fork(.62, .055, .055), fork(.40, .066, .03), fork(.2, .07, -.045), (.079, FA.y - .056, FA.z + .1)], .0036)
    else: cable("F_ctl_cable2", [pv - d * .024, mid + V((-.03, .03, .03)), fork(.62, -.05, .03), (-.045, .31, .73), (-.05, .24, .55), (-.07, .02, .47), (-.06, -.09, .43)], .0036)
cable("F_ctl_throttle", [bar(1)[4] - (bar(1)[4] - bar(1)[3]).normalized() * .15 + V((0, 0, -.015)), c + V((.17, .02, .10)), c + V((.07, .04, -.01)), (.04, .33, .82), (.03, .22, .735)], .003)
cable("F_ctl_speedo", [fork(.688, .046, .048) - tilt * .052, fork(.55, .055, .03), fork(.36, .062, -.02), fork(.12, .066, -.03), FA + V((.055, -.03, .04))], .0038); cable("F_ctl_loom", [H + V((0, -.10, -.02)), fork(.5, .02, .0), (0, .33, .755), (0, .24, .745)], .006)
# one round mirror on the left
m0 = bar(-1)[3] + (bar(-1)[4] - bar(-1)[3]) * .12; mc = m0 + V((-.055, .055, .165)); sweep("F_mirror_stem", curve_path([m0, m0 + V((-.004, .018, .05)), m0 + V((-.03, .045, .12)), mc]), .0042, "chrome", 14)
md = V((.12, -1, .06)).normalized(); lathe("F_mirror_back", [(0, -.022), (.02, -.0195), (.04, -.011), (.05, 0), (.0515, .003), (.049, .005)], mc, md, "chrome", 72); lathe("F_mirror_glass", [(.0495, .003), (0, .0035)], mc, md, "mirror", 64)
# ---------- tank trim
for s in (-1, 1):
    patch("tank_knee", tank, s, lambda u, v: (-.045 + u * .072 + v * .008, .868 + v * .045 + u * .008), .0045, "rubber", 64, 40, lambda u, v: .0014 * (1 if (v * 4.5) % 1 > .28 else -1) if abs(u) < .86 and abs(v) < .84 else 0)
    patch("tank_stripe", tank, s, lambda u, v: (.115 + u * .238, .925 + .018 * u - .035 * (u - .15) ** 2 + v * (.0165 - .010 * abs(u - .45) ** 1.3)), .0006, "cream", 120, 12)
    patch("tank_badge", tank, s, lambda u, v: (.215 + u * .052, .9265 + v * .015 * (1 - .55 * abs(u) ** 1.5)), .0045, "brass", 60, 20, lambda u, v: .0016 if abs(v) > .62 or abs(u) > .84 or abs(abs(u) - .4) < .05 or abs(v) < .1 and abs(u) < .4 else 0)
lathe("tank_neck", [(.031, -.012), (.031, .004), (.026, .006)], (0, .205, 1.004), (0, .03, 1), "steel", 64); lathe("tank_cap", [(.028, .004), (.036, .005), (.037, .009), (.037, .017), (.034, .0215), (.024, .024), (0, .0255)], (0, .205, 1.004), (0, .03, 1), "chrome", 80)
for i in range(30): a = i * tau / 30; cyl("tank_cap_grip", (.0368 * math.cos(a), .205 + .0368 * math.sin(a), 1.0145), (.0368 * math.cos(a), .205 + .0368 * math.sin(a), 1.0205), .0018, "chrome", sides=8, bevel=0)
sweep("tank_seam", curve_path([(0, y, z) for y, z in ((.366, .944), (.35, .971), (.31, .9915), (.262, 1.0035))]), .003, "paint", 10); sweep("tank_seam2", curve_path([(0, y, z) for y, z in ((.155, 1.0055), (.06, .9935), (-.03, .9705), (-.10, .9425), (-.14, .92))]), .003, "paint", 10)
for s in (-1, 1): cyl("tank_tap", (s * .04, -.02, .775), (s * .04, -.02, .80), .008, "brass", sides=20); box("tank_tap_lever", (s * .052, -.02, .782), (.02, .007, .004), "brass", .001)
# ---------- tail: lamp, blank plate, grab rail, stays
A = lambda deg, r=.387: RA + V((0, math.cos(math.radians(deg)) * r, math.sin(math.radians(deg)) * r))
t = A(143); out = V((0, -.93, .30)).normalized(); cover("tail_base", hull([(t.y + .015, t.z + .03, .02), (t.y + .0, t.z - .02, .02), (t.y - .035, t.z + .01, .025)]), -.034, [(0, .008), (.006, 0), (.062, 0), (.068, .008)], "black")
lathe("tail_ring", [(.036, .02), (.0395, .022), (.0395, .034), (.036, .037)], t + V((0, -.02, .008)), out, "chrome", 64); lathe("tail_lamp", [(.0365, .03), (.035, .046), (.026, .057), (.012, .062), (0, .063)], t + V((0, -.02, .008)), out, "red", 64)
p = A(159, .422); q = Matrix.Rotation(-math.radians(21), 3, "X"); box("tail_plate", p, (.17, .003, .115), "cream", .0012, q); box("tail_plate_back", p + q @ V((0, .004, 0)), (.178, .004, .123), "black", .0015, q); box("tail_bracket", p + q @ V((0, .022, .03)), (.03, .04, .02), "black", .001, q)
for s in (-1, 1): bolt("tail_bolt", p + q @ V((s * .06, -.0015, .04)), q @ V((0, -1, 0)), .004)
pipe("rail_grab", [(-.1, -.60, .80), (-.128, -.68, .81), (-.125, -.825, .875), (.125, -.825, .875), (.128, -.68, .81), (.1, -.60, .80)], .0072, "chrome", .055, 24)
for s in (-1, 1):
    pipe("guard_stay", [(s * .12, RA.y - .01, RA.z + .01), (s * .125, RA.y - .15, RA.z + .20), (s * .079, *A(140, .354).yz)], .0055, "frame", .05, 16); pipe("guard_stay2", [(s * .1, -.72, .745), (s * .045, *A(97, .376).yz)], .007, "frame", .02, 16)
# ---------- a leather saddlebag, strapped to the left
def bag(name, st, m, **k): return body(name, st, m, **k)
o = bag("bag_body", [(-.545, .02, .655, .52), (-.552, .038, .685, .475), (-.58, .047, .70, .455), (-.68, .052, .702, .45), (-.78, .048, .70, .455), (-.808, .038, .685, .475), (-.816, .02, .655, .52)], "leather", n=90, sides=80, square=4.2, pinch=.1); o.location.x = -.215
o = bag("bag_flap", [(-.540, .024, .712, .60), (-.548, .044, .722, .565), (-.58, .055, .726, .555), (-.68, .060, .728, .545), (-.78, .055, .726, .555), (-.812, .044, .722, .565), (-.820, .024, .712, .60)], "leather", n=90, sides=80, square=4.6, pinch=.06); o.location.x = -.215
for y in (-.615, -.745):
    sweep("bag_strap", [V(p) for p in smooth_path([(-.16, y, .60), (-.165, y, .735), (-.268, y, .738), (-.279, y, .64), (-.272, y, .50)], .02)], .011, "strap", 20, .22); box("bag_buckle", (-.2835, y, .585), (.004, .032, .026), "brass", .0015); box("bag_buckle_in", (-.2855, y, .585), (.004, .021, .015), "strap", .001)
    pipe("bag_hanger", [(-.1, y, .80), (-.15, y, .79), (-.162, y, .70)], .009, "strap", .03, 14)
shift(("tank", "seat", "side_", "oil_cap", "coil", "rail_", "bag_"), -LOW, ("seat_rail", "seat_post"))
result["objects"] = len(coll().objects); dg = bpy.context.evaluated_depsgraph_get(); n = 0
for o in coll().objects:
    if o.type == "MESH": e = o.evaluated_get(dg); me = e.to_mesh(); me.calc_loop_triangles(); n += len(me.loop_triangles); e.to_mesh_clear()
result["triangles"] = n
