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
| A tough man with curtains of hair around a slim face, a small chin and narrow shoulders | "He looks like a girl" | A square jaw (`outline`), low brows, a sturdy neck, and a lean V: broad shoulders over a narrow waist |
| A recording of somebody acting tough, as a walk (91_33) | "Obscenely goofy" | A plain, heavy walk of a real person (82_09), with a little more shoulder roll |
| Making him manly by making everything thicker | "Stupidly bulky", and the jacket became "a thick parka" | Only the shoulders and chest are broad. Waist, hips and arms stay lean |
| A jacket that follows the body like a shell, 6 mm thick | Looks padded | 3 mm cloth that hangs from chest and shoulder blades, stands open, and has soft folds that deepen toward the hem |
| Shaggy hair from about 40 thick locks thrown back over a cap | "A crappy wig", "a low poly mullet" | Smaller locks in overlapping layers that all fall from the crown, each with its own length, turn and flicked tip, close to the skull (next line) |
| Fullness made by standing every lock 3 to 5 cm off the skull | "Resting on his head like a mop" | One smooth cap about 1 cm off the skull is the hair. Broad locks grow out of it without a step and only their tips come away. Compare the distance from the middle of the head with an approved character: about 10 to 12 cm |
| A sleeve pushed into a jacket's armhole as a separate tube | A groove around the shoulder, which looked small | Lay both onto one closed, softened body made of the two (`melt` in a jacket's `shape.py`), and set the arms further out |
| Hair made by HairDeck (an AI for anime hair locks) from the sculpt's hair | The sculpt has smooth curtains, so the front came out as "one giant patch" | About 140 separate strands placed on the skull from a style picture the person gives: a parting, layers that slope down and out, tips that swing away |
| HairDeck from a picture of the hairstyle (about 100 locks) | "Trash": horn-like tufts, worm-like fringe, gaps at the forehead | Strands placed by hand on the skull, as above. Tried once more on Otto, seated and sharpened by our own script: better, but the curl sat over the wrong brow and the back was straight. Tracing a front picture beat it: point 6 under Hair in `BASES.md` |
| The Gemini drawing as a guide to style | The owner: it is not a stylistic reference | Use it for proportions only. Ask for a picture of the hair or style they want |
| Tufts growing out of one ring on the crown | "Blooms out with a raised stem, like a flower". Short tips curling up looked like horns | Strands that lie flat from the crown, start at different heights and all turn the same way |
| Edge light on lashes and brows | From the side they turned pale gray, and the far brow floated beside the face | `rim_amount` 0 for everything in `EYE_PARTS` (`ink_character.gd`) |
| Judging hair without measuring the head | The hairline sat near the top of the skull, and the forehead was "rivaling the burj khalifa" | Lower the hair, not the skull. This line once advised squashing the skull with `forehead`, and that made the misshapen head in the next line |
| Making a man's face by turning the kit's numbers (`forehead`, `eyes_in`, `lids`, `outline`) after each remark | Skull too low, eyes too close, a blank middle, features that look "glued on" | A head measured from its own pictures: `HEADS.md` |
| Enlarging a small head without looking from the side | The face moved forward over the neck and stuck out "like a snout" | `head_back`, `face_depth` and a flatter lower `profile`, judged in the side view with hair |
| A high, tight turtleneck under a tall jacket collar | Neck and collar became one tube, "like a giraffe" | An open collared shirt that shows throat and collarbones |
| A whole new body modeled for each person (the first Zeke) | Slow, and every figure had its own faults. On a finished body the same person was "a massive step forward" | `BASES.md` |
| Hair from about 190 thin strands, all one color | No large shapes: it looks cheap beside sculpted hair or a few broad locks | Big masses first, then detail: Hair in `BASES.md` |
| A jacket's shoulders shaped with the arms held out | They caved in once the arms hung: small, round shoulders | Lay them on the real muscle with its own weights, and judge them with the arms down |
| Padding between neck and shoulder | A bump beside the neck | One even slope from collar to shoulder |
| Hair laid 3 to 4 cm off an egg shape around the skull, its whole front starting at the parting | A helmet: a gap above the skull, a stretched hairline, too wide for its length | Measure the real skull with rays, keep hair within about 2 cm of it, give the hairline short roots of its own: `RADIUS`, `HUG`, `LONG` in `art/characters/otto/build/hair.py` |
| Locks drawn as paths at a height typed by hand, a few cm off the skull (Otto, three times) | Air under the hair, seen from below. More shape always meant more air | Grow it from the skin: Hair in `BASES.md`, and `hair_air.py` must not say FLOATS |
| A fringe of about ten separate locks, each with its own wave, standing 3.6 cm out (Otto) | "Spaghetti", "ten wriggling worms", and the parting of the picture was gone | Locks traced from a front picture: point 6 under Hair in `BASES.md` |
| Hair drawn only from broad sheets with rounded locks (Otto) | Sat well, but "less sharp, more flat" | Locks traced from a front picture: point 6 under Hair in `BASES.md` |
| That hair then pressed flat all over, with smaller waves | "Really flat, lost its personality, now it looks emo", and a bare forehead | Close at the roots and sides only; keep lift on top, deep waves, flicked tips and locks across the forehead |
| Hair of big separate locks lit as one smooth ball | Every lock looks flat in the game, however round it is in Blender | `"hair_form": 0.45` in `planes.json`; judge hair in the game (`face_turn.gd`), not in Blender |
| A larger head because it "doesn't fit" the body | It was too big already, and the hair looked like a wig | Put the whole figure beside Jericho first (`head_size`; Otto has .94) |
