"""The chosen look: rust-colored metal as the main color, gunmetal beneath it as the accent. Run after shape.py, in the same namespace.
Other looks once tried for the barrel armor (ivory, midnight, oxblood, heat-stained) are in Git, in versions.py of commit 31a99a6."""
# polish=.25 keeps the shine even (uneven polish looked like granite). Its shine must be that of bare metal, where the reflection itself takes the color. A clear coat, streaks, brushing or blotches
# all turn this color into lacquered wood from a distance. The bare steel chips keep it metal too, and so does a black grip.
RUST = mat('Rust', (.37, .092, .043), 1, .25, .05, 60, worn=(.42, .42, .43), worn_at=.70, grime=.75, polish=.25), mat('RustEdge', (1, .55, .36), 1, .17, .08, 90, worn=(.62, .62, .63), worn_at=.56, grime=.2)
EBONY = mat('Ebony', (.014, .012, .013), 0, .34, .5, 170, bump=.4, grime=.6, streak=(1, .5, .07))
def dye(start, change):
    for o in PIECES:
        if o.name.startswith(start):
            for slot in o.material_slots: slot.material = change.get(slot.material, slot.material)
fromiron, fromsteel = {IRON: RUST[0], IRON_EDGE: RUST[1]}, {STEEL: RUST[0], STEEL_EDGE: RUST[1]}
dye('muzzle', {BONE: STEEL, BONE_EDGE: STEEL_EDGE}); dye(('armor', 'shard'), {BONE: RUST[0], BONE_EDGE: RUST[1], GOLD: GILT}); dye('grip_scale', {WOOD: EBONY})
for name in ('receiver',): dye(name, fromiron)
for o in PIECES: # the muzzle block itself, but not the plates on its cheeks
    if o.name == 'muzzle':
        for slot in o.material_slots: slot.material = fromiron.get(slot.material, slot.material)
for name in ('top_strap', 'lower_strap', 'barrel_lower'): dye(name, fromsteel)
