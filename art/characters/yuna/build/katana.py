"""Yuna's great katana in its machine sheath, hung from her left hip, edge upward. It hangs from the hips so it never cuts through her legs."""
from shapes import *
GUN, PALE, BLACK, AMBER, GLOW = '454b57', 'c3d0d6', '23252c', 'c8842c', '5fe0ff'
MOUTH = np.array((.178, -.165, 1.035)); D = unit(np.array((.075, .83, -.50))); OUT = unit(np.cross(D, np.cross((1., 0, 0), D))); UP = np.cross(D, OUT); UP = UP if UP[2] > 0 else -UP; BOW = .16
def at(s, u=0., o=0.):      # s: along, 0 at the mouth and growing toward the tip; u: toward the edge; o: outward from her
    a = BOW * s; return MOUTH + D * (s * (1 - a * a / 6)) + UP * (u - BOW * s * s / 2) + OUT * o
OCT = lambda h, w, c=.32: [(h, w * (1 - c * 1.3)), (h * (1 - c), w), (-h * (1 - c), w), (-h, w * (1 - c * 1.3)), (-h, -w * (1 - c * 1.3)), (-h * (1 - c), -w), (h * (1 - c), -w), (h, -w * (1 - c * 1.3))]
def body(rings, name, colour, kind='metal', width=.0018, c=.32, seg=2): return done(loft([[at(s, u + du, o + do) for u, o in OCT(h, w, c)] for s, h, w, du, do in rings]), name, 'pelvis', colour, kind, width, seg, both=False)
def plate(poly, o0, o1, name, colour, kind='metal', width=.0012, inset=0., seg=2):      # an outline on the flat side: (along, up)
    p = np.array(poly, float); c = p.mean(0); q = c + (p - c) * (1 - inset); return done(loft([[at(s, u, o0) for s, u in p], [at(s, u, o1) for s, u in q]]), name, 'pelvis', colour, kind, width, seg, both=False)
def build():
    body([(s, .0265, .0145, 0, 0) for s in np.linspace(.02, .90, 15)], 'sheath_body', GUN)
    body([(-.004, .031, .0185, 0, 0), (.004, .035, .021, 0, 0), (.060, .035, .021, 0, 0), (.074, .029, .017, 0, 0)], 'sheath_mouth', PALE)
    body([(.074, .0295, .0165, 0, 0), (.090, .0295, .0165, 0, 0)], 'sheath_ring', AMBER, width=.001)
    body([(.120, .029, .017, 0, 0), (.128, .033, .0205, 0, 0), (.285, .033, .0205, 0, 0), (.300, .029, .017, 0, 0)], 'sheath_drive', BLACK, 'dark')
    body([(.845, .029, .016, 0, 0), (.858, .032, .0185, 0, 0), (.955, .030, .0170, 0, 0), (.985, .020, .0110, .006, 0)], 'sheath_tip', PALE)
    for a, b, n in ((.325, .505, 0), (.515, .835, 1)): plate([(a, -.0235), (b - .018, -.0235), (b, -.008), (b, .0180), (b - .010, .0235), (a + .018, .0235), (a, .010)], .0125, .0188, f'sheath_plate{n}', PALE)
    plate([(.545, -.0060), (.800, -.0060), (.808, -.0020), (.800, .0020), (.545, .0020), (.537, -.0020)], .0180, .0196, 'sheath_slot', BLACK, 'dark', .0004, seg=1)
    plate([(.549, -.0038), (.798, -.0038), (.8005, -.0020), (.798, -.0002), (.549, -.0002), (.5465, -.0020)], .0190, .0203, 'sheath_light', GLOW, 'glow', .0002, seg=1)
    for k in range(4): s = .352 + k * .030; plate([(s, -.013), (s + .011, -.013), (s + .027, .013), (s + .016, .013)], .0170, .0192, f'sheath_vent{k}', BLACK, 'dark', .0005, seg=1)
    for k, s in enumerate((.165, .207, .249)): done(turned([(0, .0150), (.55, .0150), (.75, .0135), (1, .0125)], at(s, .002, .016), at(s, .002, .0275), 20), f'sheath_knob{k}', 'pelvis', AMBER, 'metal', .0008, 1, both=False); plate([(s - .010, .0005), (s + .010, .0005), (s + .010, .0035), (s - .010, .0035)], .0270, .0283, f'sheath_mark{k}', BLACK, 'dark', .0003, seg=1)
    for k, s in enumerate((.140, .274)): plate([(s - .008, -.040), (s + .008, -.040), (s + .008, .040), (s - .008, .040)], -.0225, .0225, f'sheath_band{k}', GUN, 'metal', .0025)
    # the bracket that joins it to her hip plate
    a, b = at(.205, -.004, -.018), np.array((.118, -.012, 1.004)); done(turned([(0, .016), (.25, .016), (.3, .011), (.8, .011), (.85, .017), (1, .017)], a, b, 12), 'sheath_arm', 'pelvis', BLACK, 'dark', .0012, both=False)
    # guard, grip and pommel
    done(loft([[at(s, u * k, o * k) for u, o in ((.048, .012), (.038, .029), (-.030, .029), (-.044, .015), (-.044, -.015), (-.030, -.029), (.038, -.029), (.048, -.012))] for s, k in ((-.006, .95), (-.009, 1), (-.017, 1), (-.020, .95))]), 'guard', 'pelvis', GUN, 'metal', .0014, both=False)
    body([(-.020, .0215, .0145, 0, 0), (-.046, .0205, .0140, 0, 0)], 'grip_collar', AMBER, width=.0012)
    body([(s, .0175, .0125, 0, 0) for s in np.linspace(-.046, -.335, 8)], 'grip', BLACK, 'leather', .0012)
    for k in range(11):      # the crossed wrapping
        s = -.060 - k * .0248
        for g in (-1, 1): done(loft([[at(s + g * .0105 * u / .0195 + e, u * 1.06, o * 1.10) for u, o in OCT(.0178, .0128)] for e in (-.0042, .0042)]), f'wrap{k}{g}', 'pelvis', GUN if 0 else '30323b', 'leather', .0010, 1, both=False)
    body([(-.332, .0195, .0140, 0, 0), (-.338, .0225, .0165, 0, 0), (-.366, .0225, .0165, -.002, 0), (-.378, .0170, .0120, -.004, 0)], 'pommel', PALE)
    body([(-.343, .0232, .0171, 0, 0), (-.350, .0232, .0171, 0, 0)], 'pommel_ring', AMBER, width=.0004, seg=1)
