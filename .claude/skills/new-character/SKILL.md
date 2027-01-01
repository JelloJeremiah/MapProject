---
name: new-character
description: Turn a picture of a character into a playable 3D character in 3D Tabletop, in the project's cel-shaded look. Use whenever someone gives character art, a faceclaim or a posed full-body picture and wants them in the game, asks for a new character or NPC, or wants one of these characters fixed or changed.
---

# Make a character

From one posed picture to someone walking around in the game. The person does one thing: takes the picture to an image AI and brings back a four-sided drawing. You do the rest with `tools/character_kit/`.

`<kit>` below is `<python> tools/character_kit/make.py`. On the project owner's computer `<python>` is `D:/ComfyUI-3D/ComfyUI_windows_portable/python_embeded/python.exe -I`. Elsewhere it is any Python 3 with OpenCV and NumPy. Run `<kit> check` first. If something is missing, follow `tools/character_kit/SETUP.md`, and ask before downloading anything.

## The short version

This is the one route that ended in finished characters. Every step here is in the final Beatrice. `DEAD_ENDS.md` beside this file lists what was tried and dropped: read it before trying anything that is not on this list. `OTHER_SKILLS.md` lists free skills by other people for faces, clothes, expressions and shoulders. Run `<kit> skills` at the start to see which are on this computer, and offer the person the one that fits, as that file says.

**Starting from a base.** If somebody fits one of the ready bodies (`characters/base_man`, `base_lad`, `base_woman`, `base_lady`), skip the sculpt in step 2 and the body in step 5: copy the folder under the new name, and model hair and clothes around `art/characters/bases/work/<base>.blend` (`make_base.py` there makes it, and needs the downloads, which are not in Git). Give everybody a face of their own with `planes`, or they look like siblings. The example is `art/characters/zeke_new` (its README explains it): start from its `build` folder for anybody in real clothes. `Form` in `garments.py` cuts cloth to the body that is there, so chest, hands and knees can be the body's own skin. Shoulders of a jacket need care (`melt`, `on_shoulder` and `PAD` in `shape.py`): push the cloth out from the real shoulder muscle and give it that skin's own weights, or it caves in and looks narrow and round as soon as the arms hang; judge it with the arms down, beside the bare body. Cloth under a strap or over a belt takes the weights of that strap or belt. Settle it live in Blender with short runs of `shape.py`, then `<kit> outfit <name>` once.

1. **Drawing.** The person brings a four-sided drawing (step 1). Ask only what it cannot show: name, age, and whether they may be shared.
2. **Skeleton and measuring guide.** `<kit> start`, `sculpt`, `measure`, then correct `character.json` (steps 2 and 3). The sculpt is a ruler, not the finished clothes: only its proportions, joints and face position matter. Do not spend time on its colors, smudges, or small flaws.
3. **Face.** Read `HEADS.md` first: heads made only with the numbers below came out misshapen, and it holds the route to use for anybody seen up close. The ready-made face described here is for background figures. For a grown man write `"planes": {"like": "man"}`; leave `planes` out for a woman or anyone young. `<kit> head` until the face sits right, then `<kit> build` once. Then `<kit> heads <name> <reference pictures>`, and judge the bare head from the front, side and far away. Settle the head before the clothes. Then lay it over the drawing: `<kit> overlay <name> <picture> front|turned|side <eyes x,y> <chin x,y>` (10 seconds) colors every line that misses and says by how many millimetres. Read it as an instruction, and trust it over your own impression. The drawing counts for proportions only; where the owner chose differently, the owner is right.
4. **Hair.** Few, broad, solid locks matching the drawing's outline from the front, side and back. `art/characters/yuna/build/hair.py` is the example to follow. If the sculpt's hair is already good, keep it and add lines with `hair.json` (`crown` and `tips`, places in metres on the finished body) and `<kit> face <name>`. The hair must be in `body_unfinished.glb` before the clothes begin, because they keep it from there.
5. **Body and clothes.** `<kit> dress <name>`, then "Rebuilding a body and clothes" below: shape and poses in Blender, paint, and one trip into the game with `<kit> outfit <name>`.
6. **Things carried** (`gear.glb`) and **moves**: recordings of real people for standing and running, then small habits (step 5).
7. One character sheet, one `characters` test, commit, hand over (step 5).

A background figure may stop after step 3 with the sculpt's own clothes. Only then use `<kit> clothes <name>`, which flattens the sculpt's smudges (`undo` brings the old picture back).

## What good looks like here

The project's taste, learned the hard way. Check every character against it before showing anyone:

- **The target** is the cel shading of Honkai Star Rail and Zenless Zone Zero: crisp shadows in rich, tinted colors, clean light, thin colored outlines. Not paper, not pencil, not realistic.
- **Shape before shading.** If a face looks wrong, fix the head's shape first. Judge it bare, from the front, three-quarter and side, and again from as far away as players see it. A three-quarter close-up alone hides a bad jaw.
- **The front view is a V.** Widest at the cheekbones, narrowing steadily to a small chin, never wider again on the way down. A heavy jaw makes a pear.
- **Grown men**: straight nose, flat cheeks, long eyes with a heavy upper lash and a large iris partly under the lid, low brows, no blush. Never round cheeks, an upturned nose or small round eyes.
- **Hair** is solid locks in one clean color, with a real skull under it, lit as one shape. No visible strands, no muddy streaks.
- **Clothes** in clean, flat colors with crisp seams. Smudges from the sculpt look worse the cleaner the face gets.
- **Measure, then change.** When something looks off, measure it in the references and in the model, and change that number. Do not pile up small bumps by feel.
- **One part at a time**, shown early. Keep what the person already likes.

Work live when you can: if the Blender MCP plugin answers, run `tools/character_kit/blender/show_head.py` in the open Blender (its first lines say how). The plugin needs "Allow Online Access" in Blender's preferences, or Blender started with `--online-mode`. The kit works without it too.

Characters can be private. Never commit, push or upload someone's character, or put them in an outside service, unless that person says so.

## 1. The four-sided drawing

A posed picture cannot be sculpted: crossed arms and foreshortening come out fused. If the person already has a four-sided sheet (front, right side, back, left side, arms out), skip to step 2.

Give them this to paste into Gemini (Nano Banana) or a similar image AI, along with their picture. Fill in the brackets from the picture yourself, naming the things that must survive: hair color and shape, eye color, eyepatch, scars, clothing, colors.

> Turn this character into a character turnaround sheet for 3D modeling. Show the same character four times in one wide image, full body, evenly spaced and not touching: front view, right side view, back view, left side view.
> Pose: standing straight, legs slightly apart, arms held out and down at 45 degrees away from the body, hands open with fingers spread, empty hands, neutral face with a closed mouth, looking straight ahead.
> Style: clean anime watercolor with thin ink lines, soft even light, no cast shadows, adult proportions.
> All four views must match exactly: same height, same coat length, same hair, and anything on one side of the body stays on that side.
> Keep: [hair, eyes, face details, outfit, colors].
> Background: one flat pale gray color with nothing else in the picture: no text, lines, props or floor.

Check the sheet before going on, and ask for another try if: a figure touches another or the page edge, arms touch the body, the hands are fists, feet are cut off, or something is held. If back and front disagree (coat length, side of a scarf), it is usable, but see `paint` below.

Leave out weapons, bags on long straps, wings and pets. They need modeling of their own.

## 2. Cut and sculpt

1. `<kit> start <name> <drawing>`. Names look like `old_tom`. Open `art/characters/<name>/work/check_cut.jpg`: four clean figures on purple.
2. `<kit> sculpt <name>` takes 2 to 4 minutes, so run it in the background. It needs an NVIDIA card. Without one, send the `front.png` from the work folder to a friend who has the kit (with the person's permission), and put the `sculpt.glb` they send back in `art/characters/<name>/`.
3. `<kit> measure <name>` guesses the joints and writes `character.json`. Open `check_body.jpg` and `check_head.jpg` in the work folder. If the sculpt itself is bad (missing hand, flat back, melted legs), run `sculpt` again with another seed, such as `<kit> sculpt <name> 7`, then delete `character.json` and measure again. Trying three seeds is normal.

## 3. Correct the measurements

Read positions off the rulers and edit `art/characters/<name>/character.json`. The figure is about 1 tall: feet at -0.5, top of the head near 0.49. x is the character's own left, y points backward (the face is at negative y), z is up. In the back picture, x runs the other way.

If clean garments will follow (the usual route), set only `height`, `joints`, `face`, `colours`, `neck_from`, `skirt` for a coat (it makes the bones the hem swings on) and `tails` for long hair. Leave out `recolour`, `swell`, `paint`, `skip_back`, `skip_front`, `leave` and `lining`: they only repair the sculpt's look. Use `cut` and `keep` only around the face.

| Setting | How to set it |
|---|---|
| `height` | In metres, hair included. Adults 1.65 to 1.90 |
| `joints` | Red dots should sit in the middle of the limb, at the real joint. `shoulder` belongs inside the shoulder, often higher than guessed. Only the left side is listed |
| `face.eye_z`, `chin_z` | Height of the iris and the underside of the chin. The two that matter most |
| `face.half_width` | From the middle to the outside of the ear, at eye height |
| `face.front_y` | From the side picture: the skin between the eyes, not the nose or fringe |
| `face.mature` | 1 for adults, 0 for a rounder, younger face |
| `face.lids` | How far the eyelids hang: 0 wide awake, 0.2 calm, 0.35 weary |
| `face.head_scale` | 0.95 makes a big anime head smaller |
| `face.fit_skull` | `false` when a hood or helmet dents the skull. The default fits it under the sculpted hair |
| `face.eyepatch` | `"left"` or `"right"`, the character's own side. `null` for none |
| `face.look` | Resting expression, such as `{"Fcl_BRW_Angry": 0.3, "Fcl_MTH_Down": 0.2}` |
| `colours` | `skin`, `hair`, `iris`, `brow`, `eyepatch` as they are in the drawing, 0 to 255. Add `sculpt_skin` (beside `colours`, not in it): the sculpt's own cheek color, usually darker |
| `neck_from` | Where the neck goes into the clothes |
| `cut`, `keep` | Boxes `[x0, x1, y0, y1, z0, z1]` of sculpt to remove, or to protect near the face. Use `cut` for stray lumps and sculpted eyepatches or glasses |
| `recolour` | The sculptor's colors come out dull. A list of `{"from": [r, g, b], "to": [r, g, b], "reach": 0.05, "box": [x0, x1, y0, y1, z0, z1]}` turns each into the drawing's color and keeps its light and shade. Take `from` off the sculpt and `to` off the drawing. The first match wins. `above` and `below` (0 to 1) limit it to light or dark spots. If the hair changes, put its new color in `colours.painted_hair`, and in the tail's `colour` |
| `swell` | Rounds out a shape that came out flatter than drawn: `[x, y, z, radius, how far x, y, z]` |
| `skirt` | For a coat, dress or robe that hangs below the hips: `{"top_z": waist, "hem_z": hem, "open_front": true}`. `null` for trousers, tunics and short jackets |
| `tails` | Hanging things that should swing: `{"name": "scarf", "bone": "spine_03", "radius": 0.06, "colour": [r, g, b], "points": [[x, y, z], ...]}`. 4 or 5 points from where it is attached down to its end. Long hair and ponytails: `"bone": "Head"`. Capes: a wide radius. `colour` is as sculpted, and helps when it lies against other cloth. Give each its own name, without numbers. If long hair or a cape tears cloth off with it or leaves a hole in the back: `leave_colours` (a list) and `leave` (boxes) say what stays behind, and `lining` closes the hole: `{"head": [x0, x1, z0, z1], "back": [x0, x1, z0, z1], "room": [u, v, size]}`, where `room` is an empty square in `paint.png`, 0 to 1 from the bottom left |
| `paint` | How much of the drawing is laid over the `front` and `back`, 0 to 1. `mirror_back` if the back view is mirrored. `skip_back` and `skip_front`: boxes `[x0, x1, z0, z1]` where the drawing does not match the shape |

`<kit> look <name>` draws the rulers again with your numbers, including the tails and skirt.

## 4. Face, then everything

1. `<kit> head <name>` takes about 15 seconds. Open `check_face.jpg`. Repeat until the face sits right:
   - Sculpted skin or eyes showing through: correct `sculpt_skin`, `front_y` a little more negative, or a `cut` box.
   - Hair or a hat missing: correct `colours.hair`, or a `keep` box.
   - Chin or ears off: `chin_z`, `half_width`.
2. `<kit> build <name>` takes about a minute and puts them in `characters/<name>/`. Read what it prints: whether the fingers were found, and the size of each tail. A tail with only a few points means its line or color is off.
3. `<godot> --path . -s res://tests/character_sheet.gd -- "Old Tom"` (the name as the menu shows it), then open `test_output/small/character_old_tom.jpg`: face, hand, front, back, walking, running.
   - Spikes or tears that move: a joint or a tail is off. Torn at the coat: `skirt`, or its `legs_half_width` (two numbers: at the hips, at the hem).
   - Hands like mitts: the fingers were fused. Another seed often helps.
   - Doubled or shifted details: a `skip` box.
   - Specks of another color at the edge of thin cloth: the layers cross. A small `cut` box around the hidden inner layer clears them.
   - Everyone looks too stern: `face.look` with `{"Fcl_BRW_Sorrow": 0.5}` or `{"Fcl_BRW_Fun": 0.4}`.
   - Clothes look like plain color: write `art/characters/<name>/fabric.json` (the top of `tools/character_kit/fabric.py` says how: garment names, or colors for a sculpted outfit), then `<kit> fabric <name>`. Choose wool, knit, twill and so on in the character's scene, under Fabric. Leave leather, fur and metal out.
   - Face shape wrong: change `"planes"` in `character.json`, then `<kit> face <name>` (about 20 seconds) and look at `check_heads.jpg`. `forehead` below 1 squashes the skull above the brows and `eyes_in` moves the eyes toward the nose: both were overdone before, so check them against the table in `HEADS.md`. If the head is too small for the body or the neck too tall, set `head_size` (1.18 is 18% larger, hair included) and `head_down` (metres it sinks): count heads from chin to the top of the hair against the whole figure, 6.3 to 6.7 for an adult here. Enlarging a head also pushes the face forward: then look at the side view, and use `head_back` (metres back over the neck) and `face_depth` (.89 makes the face shallower while the hair stays, so the fringe hangs over the brow). A face reads as a snout when the forehead slopes back, the lips and chin stand forward, or no hair hangs in front of the brow. `"like": "man"` starts from the ready-made grown man, and anything written beside it changes that one thing. A man's face is stretched smoothly between its edges, so it cannot get dents: change `profile`, the line down the middle seen from the side, as pairs of height and how far forward, and `nose_wide`. His resting mood is `brow_flat` (.2 is relaxed, 0 stern), `brow_down` (below 0 lifts the brow off the eye), `lids` (.25 is bored) and `mouth_down`. With `hair_hue`, `hair_color` ([red, green, blue]) recolors the hair and eyebrows. Never add hollows, planes or dimples: they look like dented clay. `outline` works for every face, also beside `"like": "man"` for a squarer jaw: it is the front view as pairs of height (0 at the eyes, -1 at the chin) and half width, both in eye-to-chin lengths: measure them off a reference and the head follows. The other numbers (`bridge` for the nose, `chin`, `brow_ridge`, `eyes_wide`, `eyes_tall`, `lash`, `iris`, `mouth_wide`) are explained at the top of `finish_head.py`.
   - It prints `WARNING: heavy jaw` when the head would look like a pear from the front. Never ignore it.
4. `<godot> --headless --path . --fixed-fps 60 --quit-after 40000 -s res://tests/smoke_test.gd -- characters` must pass.

Two or three rounds are normal. The kit was first proven on two men, one with short hair, a long coat and a scarf, one in a hood, tunic and boots. It has also made a woman with a ponytail, goggles, a headset and an open jacket. Dresses and heavy armor should work but are untested: expect more rounds, and improve the kit rather than patching one character. Compare with the drawing each time, face first: that is what people look at.

## Rebuilding a body and clothes
For every named character once face and hair are right, and for an older one whose body or outfit is not good enough. Beatrice is the example: `art/characters/beatrice/build/`. Her first rebuild took about 40 minutes, mostly from repeating the whole trip into the game for one collar. Follow this order instead:

1. **List what is already approved** (figure, face, hair, moves, design) and keep it. Render the old shape and measure it before changing it. Read approved forms off the old model, as `CHEST` in `shape.py` does. Never replace them with a formula.
2. **`make.py dress <name>`** copies Beatrice's `build` folder. Change the tables at the top of `shape.py` to the new drawing, and replace the garments they do not share. For somebody new the approved shape is the drawing: measure it, and use the sculpt's body for the figure. The first pose sheet looks wrong, because the tables are still Beatrice's while arms and hands already follow the new skeleton. Fit them in this order: body tables (`TORSO`, `HIPS`, `LEG`) to the new joints, then garments from the inside out, then collars, straps and pockets last. Work in live Blender: `make.py live` opens a window of its own for the MCP add-on. Never touch a Blender the person has open.
3. **Shape, all of it, in Blender only.** After each round run `make.py poses <name>` (15 seconds) and look at `work/check_poses.png` once. First save how the character really stands and runs, about 10 seconds: `<godot> --headless --path . --fixed-fps 60 -s res://tests/save_poses.gd -- <Name>` writes `poses.json`, and the sheet then shows those poses. Without it the sheet has four made-up ones, which miss what running does. Fix everything you see in one edit, then look again. Do not go on while cloth pokes through.
4. **Paint once the shape is settled.** Skin gets warm shade, flush and light, never one flat color. Round forms are shaded by their own direction, never by outlines around them.
5. **Into the game once:** `make.py outfit <name>` (1 minute).
6. **One look, one test:** the character sheet (`tests/character_sheet.gd`) and the smoke test part `characters`, side by side. If the character works on a map, add `helper_test.gd`. Then commit and hand over.

Two trips into the game is normal. At a third, stop and find the cause in Blender.

**When approved hair is part of a one-piece sculpt**, as Jericho's was: `art/characters/jericho/build/prepare.py` tells hair from headband and eyepatch, `old_head` in his `shape.py` keeps both exactly, and `"hair_from": ["Hair", "Locks"]` in `planes.json` tells `finish_head.py` which meshes are all hair. His build is also the example for a long coat (`coat_at`, with bones and a split back), a wound scarf, shoulder plates and hands without gloves.

**Skip these**, which cost time on Beatrice and found nothing: comparing skeletons after every export (the build never touches the skeleton), the hair sway test (unless the hair changed), pictures in many moods and distances, pictures of her at work, tests before the last version, and reading whole files again. The owner looks at the result and reports small things: name any flaw you know of instead of chasing it.

**Mistakes already paid for:**
- Work out what follows which bone before removing hidden leather, or a collar copies the wrong spots.
- Layers that lie on each other share one set of weights (`w_drape`).
- `build` and `clothes` refuse to run for a character with a `build` folder, because they would bring the sculpt back.
- The front of a jacket, a collar and the chest never follow an arm: only the armhole does, and a collar takes at most a few hundredths (`COLLAR_ARM`). Otherwise running drags the coat and warps the chest.
- The chest moves as one piece with the upper spine; the bend lies below it. It hangs: fullest low, with a slope above, never straight out.
- Loose hems hang from `coat0_1`, `coat0_2` and so on, which swing by themselves. Set `coat_pace` on the scene (1.3 for a short jacket): it then hangs loose and smooth through `hair_sway.gd` and rests softly on the legs. Without it the engine's springs swing it, which twitch at every step on a short jacket. `sway_test.gd -- <Name> coat` measures it.
- Leather texture is fine and quiet. Large pale patches look like camouflage.
- A garment made for the old body does not fit the new one. Build it new instead of bending it.
- A high collar, a boxy jacket and a flat chest make a grown woman look like a child, even with the same face. Keep the neck in sight.

## 5. Hand over

Tell the person: open the project in Godot, press F5, press Tab, and click the name under Character. Say honestly what is still rough.

Matters of taste are on the character's scene, `characters/<name>/<name>.tscn`, in the Inspector: `brightness`, `cel`, `vividness`, `shadow_hue`, `shadow_light`, `line_width`, `pencil`, `face_depth` (how strongly nose, lips, lids and cheeks are painted and shaded), `dark_lashes`, `iris_depth` and `eye_shine` (how deep the irises lie, and how far the lights in them glide), `coat_stiffness`, `tail_stiffness`, `open_hands`, blinking, smirking, and `effort` (how much running shows on the face). The scene is only made once, so building again keeps them.

For sound, the same scene has `voice` (none, two female and two male), `voice_pitch`, `step_pitch` and `step_loudness`. Footsteps follow the feet by themselves. Without a `voice` the character is silent apart from steps and clothes.

For moves that suit only this character (walking, standing, running and small habits), copy `art/characters/jericho/moves/`, choose recordings of real people for running and standing (see `CLAUDE.md`), change the settings and habits, and follow the commands at the top of `make_moves.py`. Then set `own_walk`, `own_stand`, `own_run`, `own_walk_speed` and `habits` on the scene. The `characters` test checks for sliding feet and repeating habits.

**Stiff things** (tools, buckles, a pin in the hair): model them around the resting figure in `work/rigged.blend`, name each mesh after its bone, such as `thigh_r__spanner`, and save them as `characters/<name>/gear.glb`. They are drawn in the same ink. Those on `hand_l` or `hand_r` stay hidden until `InkCharacter.hold(["spanner"])`. To let a habit take something off the back, model it twice with the same thing's name (`spine_03__bat` and `hand_r__bat`) and give the habit `holds=[('bat', 1.2, 8.4)]`; `make_moves.py` must pass `holds` on in `settings`.

**Shiny metal**: a mesh with the material `Metal` uses `characters/<name>/metal.png`, whose alpha says how shiny each spot is, and a mesh with the material `Glow` becomes a small lamp. The material `Glass` is a dark visor (`glass_color`), and a `bumps.png` (a normal map) beside `metal.png` adds cut lines, screws and weave. Characters made mostly of armor or machinery come out cleaner when built from separate pieces than from one sculpt.

**Somebody who lives on a map**: `scripts/helper.gd` gives them stations to work at, a way between them, and a greeting on E. The work is habits whose `when` is the station's name, and `greet` for meeting people. Check with `tests/helper_test.gd` and look with `tests/helper_pictures.gd`.

To share a character, copy the folder `characters/<name>/` into the other person's copy of the project. `art/characters/<name>/` is only needed to change them later.
