"""The second look: the same gun in serious steel, with a heavier muzzle, a raised rib and thicker plates. Run after shape.py, in the same namespace.
The drum, the frame, the grip's shape and the underbarrel are the same as in the rust gun: the owner likes those."""
# Blued steel carries it, satin steel answers it, near-black graphite lies underneath. Even polish, hardly any blotches.
BLUED = mat('Blued', (.056, .062, .078), 1, .24, .06, 60, worn=(.30, .31, .33), worn_at=.72, grime=.7, polish=.25), mat('BluedEdge', (.38, .40, .44), 1, .18, .1, 90, worn=(.07, .085, .12), worn_at=.60, grime=.2)
SATIN = mat('SatinSteel', (.205, .205, .212), 1, .30, .06, 60, grime=.75, polish=.3), mat('SatinSteelEdge', (.62, .62, .63), 1, .18, .08, 90, grime=.2)
GRAPHITE = mat('Graphite', (.034, .036, .042), .9, .42, .08, 60, grime=.6, polish=.4), mat('GraphiteEdge', (.20, .205, .22), 1, .28, .1, 90, grime=.2)
for m in (BLUED, SATIN, GRAPHITE): EDGE[m[0]] = m[1]
def drop(*starts):
    for o in [o for o in PIECES if o.name.startswith(starts)]: PIECES.remove(o); bpy.data.objects.remove(o)
drop('armor', 'shard', 'muzzle', 'rail', 'sight_front')

# ---------- colors of what stays ----------
main, light, dark = [lambda a, b, m=m: {a: m[0], b: m[1]} for m in (BLUED, SATIN, GRAPHITE)]
for name in ('receiver',): dye(name, main(IRON, IRON_EDGE))
for name in ('top_strap', 'lower_strap', 'barrel_lower'): dye(name, main(STEEL, STEEL_EDGE))
dye('trigger', light(ROSE, ROSE_EDGE)); dye(('shoulder', 'side_plate', 'hammer'), light(STEEL, STEEL_EDGE)); dye('hammer', main(GOLD, GOLD_EDGE))
dye('', {**dark(STEEL, STEEL_EDGE), **light(IRON, IRON_EDGE)})

# ---------- plates: thicker, whole, their seams all at one slant ----------
def cuts_at(f, n, s): return [cutter([(f + i * 1.15, 11.0), (f + .5 + i * 1.15, 11.0), (f + 1.9 + i * 1.15, 13.5), (f + 1.4 + i * 1.15, 13.5)], s * 2.8, s * 5) for i in range(n)]
for s, n in SIDES:
    armor('armor_back_' + n, [(15.1, 9.4), (15.1, 14.0), (16.3, 15.1), (28.4, 15.1), (25.2, 9.4)], s, (2, 7, s * 9), (0, 0, s * 14), [bolt(16.2, 10.5, s, 3.55), bolt(24.6, 10.5, s, 3.55)], thick=1.0, cut=cuts_at(17.4, 5, s), m=BLUED[0])
    branch = leaves([(29.4, 10.7), (33.5, 12.3), (37.6, 11.9), (42.6, 13.3)], lambda a, b, h, s=s: P(a, b, s * (3.45 + swell(b) + h)), 1.6, 11)
    armor('armor_middle_' + n, [(25.8, 9.4), (29.0, 15.1), (46.4, 15.1), (43.2, 9.4)], s, (8, 9, s * 13), (0, 0, s * 9), [branch], thick=1.0, m=BLUED[0])
    armor('armor_front_' + n, [(43.8, 9.4), (47.0, 15.1), (53.5, 15.1), (53.5, 9.4)], s, (15, 10, s * 11), (20, 0, s * 25), [bolt(52.5, 10.5, s, 3.55)], thick=1.0, cut=cuts_at(46.7, 4, s), m=BLUED[0])

# ---------- a raised rib from the frame to the muzzle ----------
holes = [cutter([(17.6 + i * 5.0, 15.85), (21.0 + i * 5.0, 15.85), (21.6 + i * 5.0, 16.75), (18.2 + i * 5.0, 16.75)], -3, 3) for i in range(7)]
piece('rib', [slab([(12.0, 15.0), (53.8, 15.4), (53.8, 17.3), (53.2, 17.7), (13.6, 17.7), (12.0, 16.6)], -1.05, 1.05, BLUED[0], .2, .2, cut=holes), slab([(14.4, 17.6), (46.0, 17.6), (45.8, 17.95), (14.7, 17.95)], -.62, .62, GRAPHITE[0], .1)], (8, 17, 0), (0, 8, 0))
piece('sight_rear', [slab([(-2.6, 14.4), (11.4, 14.9), (11.4, 16.5), (10.8, 17.0), (3.4, 17.0), (1.6, 18.5), (-.4, 18.5), (-2.0, 16.4)], -1.05, 1.05, BLUED[0], .2, .2, cut=[cutter([(-4, 17.6), (6, 17.6), (6, 20), (-4, 20)], -.34, .34)]), *[rod(-.62, -.3, .13, GOLD, 0, 12, u=18.05, x=s * .68) for s, _ in SIDES]], (-2, 19, 0), (0, 12, 0)) # carries the rib on over the frame
piece('sight_front', [slab([(46.6, 17.5), (53.4, 17.5), (53.2, 19.3), (52.0, 19.3), (49.4, 18.0)], -.34, .34, SATIN[0], .1), rod(53.1, 53.5, .24, GOLD, .03, 20, u=18.85)], (16, 17, 0), (0, -20, 0))

# ---------- the muzzle: longer, wider and taller ----------
BIG = twin([(2.0, 17.7), (3.45, 16.3), (3.45, 11.0), (2.95, 10.1), (2.95, 9.2), (4.15, 7.8), (4.15, 2.4), (2.5, .4)])
ports = [cutter([(55.3, u), (59.2, u + .8), (59.2, u + 1.6), (55.3, u + .8)], -6, 6) for u in (10.9, 12.7, 14.5)]
piece('muzzle', [facing(BIG, 53.9, 61.0, BLUED[0], .7, .75, cut=[rod(50, 64, 2.0, STEEL, 0, u=BORE), *ports], bevel=.1), tube(58.5, 63.0, 1.75, 3.05, GRAPHITE[0], .2, 64, u=BORE, cut=[rod(61.9, 65, .5, STEEL, 0, 16, u=BORE + math.sin(a) * 3.1, x=math.cos(a) * 3.1) for a in [i * PI / 4 for i in range(8)]]), tube(62.4, 63.3, 1.8, 2.3, SATIN[0], .1, 64, u=BORE), tube(54.4, 57.4, 1.4, 1.95, PHASE, 0, 40, u=BORE),
    facing(twin([(1.5, 15.9), (2.2, 15.2), (2.2, 11.9), (1.5, 11.2)]), 60.8, 61.45, SATIN[0], .15, cut=[cutter([(60, u), (63, u), (63, u + .42), (60, u + .42)], -1.25, 1.25) for u in (12.4, 13.35, 14.3)]), tube(60.8, 61.4, .42, .8, SATIN[0], .06, 28, u=9.6), rod(60.8, 61.2, .45, PHASE, 0, 20, u=9.6)], (17, 1, 0))
for s, n in SIDES: piece('muzzle_cheek_' + n, [slab([(54.6, 7.2), (60.0, 7.2), (60.0, 5.0), (58.2, 3.0), (54.6, 3.0)], s * 4.0, s * 4.65, SATIN[0], .22, .28, both=False), bolt(55.6, 6.2, s, 4.6, .42), bolt(55.6, 4.0, s, 4.6, .42)], (19, -2, s * 12), (0, 0, s * 35))
result = {'pieces': len(PIECES), 'triangles': sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in PIECES)}
