"""Versions of the gun that differ only in the armor on the barrel. Run after shape.py, in the same namespace.
The first is JerichoGun itself; the others are copies that share its shapes and have an "apart" slider of their own."""
MIDNIGHT = mat('Midnight', (.007, .015, .042), .90, .30, .18, 50, bump=.1, streak=(1, .1, 1)), mat('MidnightEdge', (.20, .26, .37), 1, .27, .3, 90, worn=(.03, .05, .11), worn_at=.52, grime=.3)
WINE = mat('Oxblood', (.040, .003, .007), .1, .20, .22, 45, worn=(.02, .004, .006), worn_at=.70, bump=.08), mat('OxbloodEdge', (.38, .22, .085), 1, .32, .2, 60, worn=(.10, .008, .014), worn_at=.47, grime=.3)
STAIN = [(.0, (.20, .20, .205)), (.30, (.24, .215, .17)), (.46, (.36, .20, .055)), (.60, (.26, .06, .055)), (.72, (.11, .035, .16)), (.86, (.018, .055, .24)), (1., (.02, .12, .22))]
HEAT = mat('HeatStained', (.2, .2, .2), .95, .27, .16, 55, bump=.1, heat=STAIN), mat('HeatStainedEdge', (.5, .5, .5), 1, .22, .15, 90, grime=.3, heat=[(p, tuple(min(1, v * 1.7 + .10) for v in c)) for p, c in STAIN])
# Rust-colored coating, matte and even like that on military guns, chipped down to bare steel. Never streak, brush or gloss it:
# in this color all of those look like lacquered wood from a distance. Black grip, because walnut beside it does the same
COPPER = mat('Copper', (.255, .068, .034), .8, .44, .06, 900, worn=(.36, .36, .37), worn_at=.685, bump=.04, grime=.8), mat('CopperEdge', (.62, .61, .60), 1, .24, .15, 90, worn=(.255, .068, .034), worn_at=.56, grime=.2)
EBONY = mat('Ebony', (.014, .012, .013), 0, .34, .5, 170, bump=.4, grime=.6, streak=(1, .5, .07))
def version(name, armor, y, z, leaf=None, grip=None):
    root = ROOT.copy(); root.name = 'JerichoGun_' + name; root.animation_data_clear(); COL.objects.link(root); root.location = (0, y, z); root['apart'] = 0.0
    for o in PIECES:
        n = o.copy(); n.name = o.name + '_' + name; COL.objects.link(n); n.parent = root
        for d in (n.animation_data.drivers if n.animation_data else []): d.driver.variables[0].targets[0].id = root
        for slot in n.material_slots:
            new = {BONE: armor[0], BONE_EDGE: armor[1], GOLD: leaf if o.name.startswith('armor_middle') else None, WOOD: grip}.get(slot.material)
            if new: slot.link = 'OBJECT'; slot.material = new
    return root
VERSIONS = [ROOT, version('midnight', MIDNIGHT, 1.0, 0), version('oxblood', WINE, 0, -.52), version('heat', HEAT, 1.0, -.52), version('copper', COPPER, .5, -1.04, GILT, EBONY)]
