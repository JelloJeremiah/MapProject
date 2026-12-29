"""The sleek gun with copper accents: gunmetal leads, copper is saved for a few places the eye goes to. Run after sleek.py, in the same namespace.
The copper is the metal of the rust gun (finish.py), with quieter edges. All gold turns to copper too, so there is one accent, not two."""
COPPER = mat('Copper', (.37, .092, .043), 1, .25, .05, 60, worn=(.42, .42, .43), worn_at=.70, grime=.75, polish=.25); COPPER_EDGE = mat('CopperEdge', (.72, .29, .16), 1, .18, .08, 90, grime=.2)
EDGE[COPPER] = COPPER_EDGE
steel_to = {GUN: COPPER, EDGE[GUN]: COPPER_EDGE}; silver_to = {SILVER: COPPER, EDGE[SILVER]: COPPER_EDGE}; gold_to = {GOLD: COPPER_EDGE}
if GOLD in EDGE: gold_to[EDGE[GOLD]] = COPPER_EDGE
dye('drum', steel_to); dye('pommel', steel_to); dye('trigger', silver_to); dye('muzzle', silver_to)
dye(('inlay', 'dial', 'ampoule', 'yoke', 'grip_scale'), gold_to); dye('lower_strap', {GOLD: SILVER}) # lettering in copper is hard to read
dye(('hammer', 'sight_front', 'barrel'), silver_to) # the barrel's silver is the thin frame around each line of light
dye('shroud', steel_to) # the block around the muzzle; its lip and screws stay silver
dye('slide', {INK: COPPER, EDGE[INK]: COPPER_EDGE}) # the louvres above the muzzle and the rings on the guide rod
# A long plate let into each side, right above the line of light, following the seam over it
PLATE = [(17.1, 5.5), (16.2, 6.15), (36.15, 6.15), (37.15, 7.0), (48.45, 7.0), (49.45, 6.15), (58.75, 6.15), (58.1, 5.5)]
for s, n in SIDES: piece('band_' + n, [fine(PLATE, s * (W - .2), s * (W + .05), COPPER, .06, both=False, cut=[seam([(f, 5.0), (f + .9, 7.4)], s, W + .05, .06, .12) for f in (22.6, 29.6, 42.4, 53.4)])], (6, 6, s * 7))
result = {'pieces': len(PIECES), 'triangles': sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in PIECES)}
