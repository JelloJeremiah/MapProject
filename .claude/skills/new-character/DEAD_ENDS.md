# Tried and dropped: do not go back

Each of these was built, looked at and thrown away or replaced. If one seems like a good idea again, it needs a new reason, and the person's yes.

| Tried | Why it was dropped | Do this instead |
|---|---|---|
| People modeled from formulas, without looking (first Jericho) | Lifeless shapes, "trash" | Tables of outlines measured from the drawing, seen in live Blender every round |
| A whole VRoid Studio character | Looks like everyone else's | Only its face, ears, neck and hand shapes, refitted by the kit |
| Sculpting from one posed picture, a bust or a head | Fused limbs, flat panels, an invented back | The four-sided drawing, whole figure, arms out |
| A local image model for the drawing | The owner prefers Gemini's style | The Gemini prompt in the guide |
| Using the sculpt as the finished clothes | One lump with muddy color, cloth that bends with the legs | The sculpt is a measuring guide. Build the garments as pieces |
| Cleaning or repainting the sculpt's picture (`clothes`), pasting the drawing on it (`paint`, `recolour`), enlarging the drawing (`redraw.py`) | Hours of patching blotches that new garments replace anyway | `paint.py` in the character's build folder, from clean flat colors |
| A face painted on the sculpt | Melting, painted-on eyes | The built face |
| Pushing planes, hollows or dimples into a face | "Dented clay" | One smooth surface between a few drawn lines (`outline`, `profile`) |
| Judging a head from a three-quarter close-up | Hid a head like a pear | Bare head from the front, side and far away |
| Pencil hatching and watercolor shading | The owner moved on to cel shading | `cel` at 1 |
| Heads without a skull | Masks and stapled-on hair | `finish_head.py`, part of every build |
| Hair as ribbons of strands, or many thin locks | Lost the style | Few, broad, solid locks that match the drawing's outline |
| Restyling hair the person already likes | They wanted detail, not a new style | `hair.json` adds lines and leaves the shape |
| Godot's spring bones for long hair | Trembles on fast monitors | Bones named `hair_<lock>_1`, `_2`, moved by `hair_sway.gd` |
| Runs and stances animated by hand | Blocky | Recordings of real people, fitted by `make_moves.py` |
| One or two idle habits, played often | Annoying | At least 3 for each way of moving, rare and random |
| Rebuilding a whole approved character at once | Lost what was liked (second Jericho) | List what is approved, keep it, compare old and new |
| Bending an old garment onto a new body | The collar sank into the shoulders | Build that garment new |
| Checking poses only in the game | About ten trips for one collar | `make.py poses`, 8 seconds |
| Squeezing an approved chest shorter, because its cleavage line looked too tall | Flat disks that defy gravity, twice | Leave the shape alone. Lower only the painted line in `paint.py` |
