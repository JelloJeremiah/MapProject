# How we make characters now: dress a finished body

Decided on 1 January 2027. The body is no longer built for each person. Four finished bodies are ready, with our skeleton, hands, feet, a built face with its expressions, and plain underclothes. You give one of them a face, hair and clothes. The owner called the first person made this way "a massive step forward" over the same person built from scratch.

| Base | For |
|---|---|
| `base_man` | grown men; broad shoulders over a narrow waist |
| `base_lad` | slighter or younger men |
| `base_woman`, `base_lady` | grown women; look at both and take the closer figure |

They are not in the Tab menu, because nobody plays them. To see one: `<godot> --path . -s res://tests/character_sheet.gd -- "Base Man"`, then open `test_output/small/character_base_man.jpg`.

Everything needed is in the project: `characters/base_<x>/` is the version the game draws, and `art/characters/bases/work/<x>.blend` the whole body to dress, with no cloth in the way. Use the sculpting route in `SKILL.md` (steps 2 and 3) only for somebody none of the four fits: a child, a giant, a creature, somebody very heavy.

For hair in big masses, and somebody dressed on `man_slim` from the start, see `art/characters/otto`. After dressing anybody, compare head and neck with a finished character side by side: the base's head is rather too big than too small (`head_size`, `head_down` in `planes.json`; Otto has .94 and .026).

The example is `art/characters/zeke`. Its `README.md` says which file changes what.

## The steps

1. **Pictures.** The four-sided drawing (step 1 of `SKILL.md`) gives proportions and clothes. It is not a guide to style. Ask for one more picture that shows the hair they really want.
2. **Start from the base.**
   - Copy `characters/base_<x>/` to `characters/<name>/` without the `.import` files, and rename the scene to `<name>.tscn`.
   - Copy `art/characters/bases/<x>/planes.json` to `art/characters/<name>/planes.json`.
   - Copy `art/characters/zeke/build/` and `fabric.json` beside it. For a man, copy `proportions.json` too and keep `bases/work/man_first.blend`: the clothes are cut on the man with his first, longer legs, where all heights in `shape.py` fit, and `make.py` gives the finished figure the proportions of `base_man` as its last step. For another base leave that file out and change the line in `build/shape.py` that loads `man_first.blend`; `build/hair.py` names `base_man` as well.
   - Do not run `make.py dress`: it copies the older kind of build folder, which makes its own body.
3. **Face.** Everybody gets a face of their own in `planes.json`, or people on one base look like siblings. Read `HEADS.md`. Settle it on the bare head, from the front, the side and far away: `<kit> face <name>`.
4. **Hair: big shapes first.** See below.
5. **Clothes.** See below. Work in live Blender with `shape.py` alone (10 seconds a look). Nothing goes into the game yet.
6. **Into the game once:** `<kit> outfit <name>` (2 minutes), then `build/scalp.py` if the hair is dark and the skin light, then Godot's import.
7. **Look and test once**, as in step 5 of `SKILL.md`: standing, walking, running, jumping, and with every habit that moves the arms.

## Clothes that fit

- **Cut cloth to the body that is there.** `Form` in `build/garments.py` feels all around a chest, a leg or an arm. A garment starts from that surface, adds its own room, bridges hollows (`hull`), hangs, and only then gets folds. Never draw a garment from a table of sizes beside the body.
- **Let the body show.** Throat, chest, hands and knees are the body's own skin, and a hole in the cloth is a real hole with that skin behind it. Skin hidden under cloth is removed at the end.
- **Cloth follows the skin below it.** It asks that skin which bones to follow (`asks`). Cloth under a strap or over a belt takes the weights of that strap or belt, or one sinks into the other (`w_strap`).
- **Shoulders of a jacket are the hard part.** They must lie on the real shoulder muscle: body and sleeve become one softened form (`melt`), pushed out from the muscle by a small pad (`PAD`, `CORNER`), with the muscle's own weights (`on_shoulder`). Otherwise they cave in when the arms hang, and look small and round.
- **Judge shoulders with the arms hanging, beside the bare body.** In the pose with the arms out everything looks right.
- **From collar to shoulder there is one even slope.** Padding beside the neck makes a bump that is seen at once.
- **A centimetre counts.** On the grown man, shoulders 25 cm from the middle were too small, 28 too broad, and 27 right. Change one number, compare, stop.
- **Say where a hem ends on the body** ("at the hips"), and check it from the front, the side and in a leap. The lower back of a jacket follows the hips, or the belt comes through.
- **Proportions first, then cloth.** `man_slim` has a long trunk, which Jericho's coat and scarf hide. On Otto, in a short open jacket, the owner saw it at once: first "so wide for a slim lower body", and after only his clothes were made narrower, "too skinny for his height, like his body is compacted in, his torso is really tall". Never squeeze shoulders to cure a top-heavy look. Measure the trunk (shoulder joint to hip joint) in heads: 1.9 is right here, Otto had 2.06, because his head is small. `proportions.json` cures it (`trunk` brings shoulders, arms, neck and head down, `hip` makes the legs longer, the rest gives width). Take some from both: all of it from his height made him stout. The jacket: a hem nearly as wide as the shoulders, full trousers. Judge beside somebody whose frame is right, in the real stance and in every running pose: `live_clothes.py` in `art/characters/otto/build/` shows him with proportions and final head, and prints the widths. The front of a jacket must follow hips and waist, not only the ribs (`FRONT_HIPS`), or vest and belt cut through it in a stride.
- **Collars are ruled from two lines**, the fold round the neck and the outer edge, with the front edge one straight line. Never cut them out of a tube around the neck: that gives blunt points and a sailor's cape. A jacket's collar begins in the seam with the lapel and its fold runs into the lapel's roll. Lay it on the whole jacket surface, before that is cut away underneath, or its edge frays (`shirt_collar` and `collar` in Otto's `shape.py`).
- **A collar stands, a lapel rolls.** A leaf that lies along the shoulder muscle looks flat and wide (the owner saw it at once). A shirt's collar stands up the neck and its leaf falls steeply, 3.6 cm down for 1.5 cm out; the jacket's collar stands close behind it, so only a band of white shows at the sides. A lapel's fold stands about 2 cm off the chest, with a hollow behind it and an open notch. Sun from the front still flattens all of this in the game, so the light on the roll, the shade in the hollow and the shadow under every edge are painted too (`ROLL` in Otto's `paint.py`).
- **What is buttoned really overlaps.** A vest is two halves, one lying a few millimetres over the other, each with its own edge, piping and point at the hem, not one sheet with a painted line (`vest` there).
- **A feather's barbs sweep up toward its tip**, broad on one side and narrow on the other, parted in two or three places only (`quill` there).
- **A figure that is wrong for everybody is changed on the base** (`torso` in `make_base.py`), never with thicker clothes. Whoever wears that base is then built again.

## Hair

**Shape hair live through the Blender MCP**, lock by lock against the picture. The scripts below seat it, fill it and measure it; they are not the way to find its style (Otto took seven versions that way).

**Hair is grown from the scalp, never laid over it** (the owner, 1 January 2027, after three rejected versions: "hair should be built from the scalp, thats the entire point"). In this order:
1. Draw the hairline first (`LOW`), then a solid body of hair on the real skin: nothing at the hairline and the parting, thickest away from them. All volume comes from this.
2. Every lock starts in the skin, lies on that body and is filled down into it. A front row roots in the hairline itself. Only past the hairline may hair hang free, a few millimetres from the face.
3. Never type the height of a lock by hand. More volume means a thicker body, not locks that stand higher.
4. `make.py face` ends with a line AIR (`tools/character_kit/hair_air.py`): if it says FLOATS, it is not finished. Then look from below in the game: `face_turn.gd -- <Name> below`. Eye level hides the gap.
5. Bring the hairline down. The bases have tall foreheads, and games in this style cover them: about 4 cm above the brows in front (`LOW` 80), not 6 (the owner found this).
6. Trace the hair from a front picture; this is what finally worked (Otto, 2 January 2027, after seven versions drawn from the head outward). Ask the person for a straight front view if there is none. Find the scale from the eyes and the chin, and check that hairline and brows fall on the model's too. Then a lock is a row of points of the picture, each with how many centimetres it stands off the head: `t(x, y, h)` in Otto's `hair.py`. Heights that work: .9 in the parting, 2 to 3 just beside it where the hair rises, 1 over the brow, .7 at a tip resting on skin. Where the picture cannot tell the depth (the outline), give it as the fourth number. Order: outer locks first, the edge of each side last.
7. Every lock is a broad blade (3 to 4 cm, much overlap) with a low sharp ridge, never a tube (`strand`). Crown, sides and back come from `fall`: the same waves, each lock a little later in the wave than its neighbour, ends flicking to alternate sides. Under a lifted parting lie dark roots that rise out of the hairline (`deep` .9, which also keeps the game's shine off them).
   Where hair turns at an angle, use `panel`, not `strand`: a folded piece between an inner and an outer edge, whose `corner` stays sharp. A middle parting is an M: the sides meet in a V just above the hairline, rise to a corner on each side and fold down. Rounded locks that meet higher up look like a parting in the wrong place. Keep the point of the V as light as the rest of the hair, or the dark roots behind it swallow it in the game; zoom in there to check.
   Seen from the side, hair must fray out and never lie flat to the tip (the owner; Jericho's is the measure). Use `fray`: a broad wedge that follows the head for half its length, then leaves it and ends in a point in the air. Lay four layers from the neck up, each ending above the one below, every tip at a height and a distance of its own. At the sides a tenth of Jericho's hair stands more than 5.5 cm off the skull, of Otto's 3.0 (1.5 when he looked flat). On the crown let locks droop before they flick, or they stick out like a straw hat. Front locks swing out from the face with `SWING`, which changes nothing seen from the front; then look at the temples for bare skin.
8. Put the game beside the person's picture, from the picture's own angle, in every round. Three rounds went wrong because only the last complaint was fixed and the picture was not looked at again.
9. Lay render and picture over each other at every step: `live.py` beside Otto's `hair.py` does it in the open Blender (start, build, front, sides).

Copy `grown`, `skin`, `shell`, `traced`, `strand`, `panel`, `fall` and `fray` from `art/characters/otto/build/hair.py`. Yuna, Zeke, Jericho and Beatrice are older and all say FLOATS.


Compared side by side, the two best heads of hair here have one thing in common: large, clear shapes first, and detail that follows them.

| Result | How it was made |
|---|---|
| Jericho, very good | Sculpted whole from his picture. The shape was kept exactly, and `hair_detail.py` added shaded sides and light strokes along each spike |
| Beatrice, very good | Broad locks placed by hand from her drawing and corrected until the outline matched from every side. Each lock has a dark edge, a shaded side and one crisp light |
| Yuna, weaker | The same way, but never corrected against the drawing. All locks are equally wide and soft: "noodles" |
| Zeke, weaker | About 190 thin strands on the skull, all one brown, with no large shapes to carry them |

So:
1. Get the outline right from the front, side and back, as if cut from black paper.
2. Divide it into 8 to 15 large masses of different sizes: fringe, sides, crown, back. Overlap them and let few be alike.
3. Only then split the ends and add a few thin locks along the same flow.
4. Paint each mass with a darker root, a shaded side and one crisp light, never one flat color.
5. Lay it over the picture and correct it at least twice. That round is what made the difference.

For short or shaggy hair, sculpting the whole figure from a picture of the wanted hairstyle and keeping that hair is the route to try first. It worked for Jericho. Jericho's own sculpted hair now sits on two of the bases (see below): head and hair moved over together as one piece, so nothing had to be refitted. Sculpting new hair for a base's own head has still not been tried: say so, and write down here how it went.

## Moving somebody finished onto a base

For a character who already has good clothes, hair and a face of their own. Tried on 1 January 2027 with Jericho and Beatrice on two bases each. The owner had the lad and the lady removed and at first preferred the originals ("too bulky", a waist "pencil thin", a jacket "floating around her body"). After the changes below the new Jericho and Beatrice replaced the old ones.

- `art/characters/bases/refit.py` does it. The old build runs unchanged, then every point moves by the measured difference between the old figure and the base. Head, hair and face come over whole, only scaled and set on the new neck.
- Keep the finished outfit's own scripts in a folder `first/` and copy `art/characters/jericho/build/` (long coat, bare hands; its `shape.py` runs `first/shape.py` and then refits) or `art/characters/beatrice/build/` (short jacket, gloves, gear). The numbers that fit one person to one base are at the top of `shape.py`. A second base needs its own folder, name and numbers.
- Copy the pictures and the scene from the old character's folder, without `.import` files, then `<kit> poses <name>` and `<kit> outfit <name>`.
- What hangs free (a coat below the belt) must not follow knees, crotch or chest. Stiff things (pads, plates, pouches, buckles) move as one piece. The side of a jacket keeps clear of the arm's movement (`body`), or it tears at the armpit. A tight top is laid anew over the new chest (`cloth`).
- A base's figure is not the character's. Compare the widths at chest, waist and hips with the old figure first. `like=(.5, 1.05)` goes half the way back to the old one (5% larger, because the base is taller), `leg_like` does the same for the legs.
- A jacket keeps the air it had around a fuller body, and then floats on a slim one. `close` is the share of that air that stays (.55 for Beatrice), `hem_room` how far the hem clears the trousers.
- Check proportions in numbers before any cloth: hip height as a share of chin height (Jericho .61, the download .66), width between the shoulder joints (Beatrice 28 cm, the download 19), head against body. The owner saw the difference at once: "squished", "bobble head". Such faults are mended on the base with `build` in `make_base.py` (longer trunk, shorter legs, more width), not with cloth. The woman and the lady have it since 1 January 2027; the man Zeke wears does not.
- Jericho uses `man_slim`: the man with a longer trunk and wide but not thick shoulders.
- Somebody already finished can get a longer trunk and shorter legs without building anything again: `bases/reproportion.py <from> <to> <hip height>` makes a copy to compare (10 seconds, then Godot's import). Paint, face and hair stay. `hips=1.15 thighs=1.18` and so on widen him from the waist down: a broad chest needs hips and legs to match, or the owner sees "a strong body on string bean legs". Once chosen, write the same numbers into `proportions.json` beside the character's `build`, as Zeke has: `make.py` then does it last, every time. After Zeke's `gear.py`, run `make.py face zeke`.
- A man's coat takes `straight` in the numbers for `refit.py`: its sides fall straight from under the arms and its front is eased in at the ribs. Without it the coat swelled at the armpit, and the owner saw breasts. Judge a chest with the arms hanging (`make.py poses`), beside the original in the same pose. `man_slim` exists only to dress (`bases/work/man_slim.blend`). Thick cloth adds bulk too: `grow`, `leg_ease` and `room` say how much.
- The base's skeleton must be called `Armature` in the finished file, or the character stands with the arms out and nothing moves.

## Changing or adding a base

`art/characters/bases/make_base.py` makes the bases from downloaded bodies, and its first lines hold the commands. The downloads themselves are not in the project, so only the project's owner can run it. Everybody else can dress the finished ones.

Save a Blender file that is meant for the project with `bpy.data.libraries.write`, as `make_base.py` does. A normal save stores the user name of the computer in it.
