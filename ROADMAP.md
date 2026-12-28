# Roadmap: where we are and what comes next

Read this with `SPEC.md` (the full vision) and `CLAUDE.md` (how the project works).
Update it at the end of every session: tick what is done, note what the owner said.

## Where we are (27 December 2026)
- The owner chose to stay with Godot and picked the painterly style.
- Built: a shared map kit, a valley map with a vast backdrop, a plain test moor, four moods, the Tab look menu, three quality levels, and an animated hooded ranger.
- The owner wants the world and graphics improved before more character work, and does not want mechanics such as a free camera for now.
- Group 1 (weather and living air) is done and approved by the owner. It needed no downloads.
- Group 2 has begun. The owner found the first cliffs too terraced, so they were reshaped into buttresses and rough chunks. The waterfall, pool and river are built too. All await the owner's test.
- The owner said the river looked like a flat floor and ignored the player. It was rebuilt: see-through water, visible currents, and rings and splashes around characters. The owner mostly likes it, but wanted moving characters to push a wave ahead of them instead of leaving rings behind. That bow wave is built, awaiting the owner's test.
- The owner asked for planar reflections, bloom and color grading. All three are built. The owner found the moon a fireball and the runes blinding up close but dull from afar; the moon now has a painted face and the runes glow evenly at any distance. Awaiting the owner's test.
- Fixed at the owner's request: flowers no longer stretch into rings underfoot, and grass springs back when the character jumps.
- The owner prefers to open the game and look, rather than be sent pictures.
- The undergrowth is built from the free Quaternius Stylized Nature MegaKit, which the owner put in `assets/nature/` (CC0). Awaiting the owner's test. The pack also holds trees, pines, dead trees, rocks and path stones, not used yet.
- The owner has not yet given a verdict on how the ranger looks and moves.
- Speed on the owner's laptop (RTX 5060, 2560x1600 full screen) with undergrowth: Low 244, Medium 107, High 70 frames per second, High 68 to 74 in weather, and High 71 in the river (measured with the game closed). High was 61 before; shadow detail on High was halved (atlas 8192 to 4096, reach 200 to 160 m) to pay for the plants. Keep High above 60.
- Characters came forward again at the owner's request: the ranger is only a placeholder, and the table's own characters should be built from their anime art. The first is Jericho, a player character: a jaded, sarcastic, witty gunslinger from a low sci-fi world, in the spirit of FF7 (not space, not steampunk, not fantasy). Must keep: rusty copper hair, eyepatch, embroidered scarf. His outfit is free.
- Jericho's first version is modeled in Blender 5.3 by `art/characters/jericho/make_jericho.py` (see `preview.png`), on the shared skeleton. Awaiting the owner's verdict on his look. Not in the game yet: next come export, painting with `PaintKit`, the existing animations, a swaying scarf and blinking. He has about 84,000 triangles, so measure speed when he goes in.
- The owner rejected a VRoid Studio version. Blender guides (`blender-*` skills) are installed on the owner's computer, not in this project.
- The owner rejected the hand-scripted Jericho too ("trash") and wants the look of cel-shaded anime games such as Honkai Star Rail and Valkyria Chronicles. Do not model people from formulas again. New route: sculpt shapes from pictures with TRELLIS.2, use a proper anime base for the face and body, clean up and rig in Blender, and write an anime character shader in Godot.
- TRELLIS.2 was tested on 27 December 2026 and works on the owner's laptop, 1.5 to 2 minutes a model, in a separate ComfyUI at `D:/ComfyUI-3D` (see `tools/character_kit/2_sculpt.py`). Folds, hair, scarf and coat come out very well. Colors come out far too dark, so paint them ourselves. Pictures cut off with straight edges, and close-up busts, come out as flat panels. A full-body, evenly lit front picture with the arms out gives a complete figure with hands, boots and correct colors, but it copies the picture's design faithfully: a plain picture gives a plain model, and faces lose their mouth and eyes. Next: a proper anime full-body picture of gunslinger Jericho (no gun for now, as the owner asked), then sculpt, face, rig, paint, shader.
- The owner supplied a four-sided drawing of Jericho (`art/characters/jericho/reference_turnaround.jpg`), which replaces the scripted design. Sculpting from its front view gives a proper anime figure with good colors. Best of four: detail 1024, seed 123, saved as `art/characters/jericho/jericho_sculpt.glb` (not in Git; can be made again). Still wrong: the eyepatch is a loose ring, the visible eye is pale, the back is invented (the tool saw only the front), and it is one solid 200,000-triangle piece with no skeleton. Next, if the owner likes it: new face and eyepatch, back painted from the drawing, lighter mesh, skeleton, shader, then the valley.
- Jericho's head is rebuilt on that sculpt: painted face, green eye with four lid positions for blinking, a slight smirk, and a solid eyepatch with a strap. Steps are in `art/characters/jericho/face/`; the result is `art/characters/jericho/jericho_face.blend` (not in Git; can be made again). The owner rejected this painted face (melting, messy ears, painted-on eyes) but likes the rough hair. Head-only pictures always come out flat in TRELLIS.2, so always give it the whole figure. OpenCV lives in `D:/ComfyUI-3D/opencv` for measuring renders against drawings. Known rough spots: neck and jaw edges up close, plain ears without earrings, blurry headband, headband missing its color at the back. Next: paint the back, sides and headband from the drawing, scarf embroidery, lighter mesh, skeleton, shader.
- Jericho now has a properly built face: the face, ears and neck of a VRoid Studio model (none of its clothes or hair) fitted under the sculpted hair, with a new headband, eyepatch, earrings and extra hair locks. It blinks, talks and smirks. The target look is Valkyria Chronicles: pencil hatching in shadows, sketchy outlines, muted watercolor. A trial of it runs in Blender only, not yet in Godot. Steps are in `art/characters/jericho/face/README.md`; the result is `art/characters/jericho/jericho_built_face.blend` (not in Git; can be made again). The owner liked it and asked for small fixes and a less chibi, more mature face.
- Jericho's mature version: longer leaner face, narrower eye, head 7% smaller, tidied hair, a repainted coat back (seams, half-belt, vent, from the drawing) and gold leaf stitching on the scarf (our own design). Result: `art/characters/jericho/jericho_mature.blend` (not in Git; steps 10 and 11 in the face README make it again). The owner approved him for the game. Known rough spots: a light fleck on the nose at some angles, slightly leaf-shaped hair tips at the back of the head. For the Godot shader: light the face as a simple rounded form, and do not let the face or sidelocks cast shadows on it, or patches appear around the mouth.
- Jericho is in the game (27 December 2026): Tab, then Character. The ranger stays the default, and every start begins with him. Jericho has about 56,000 triangles, uses the ranger's animations, blinks, sometimes smirks while standing, and his coat and scarf swing on their own bones. Drawn with the pencil shader. No measurable cost: High 89 against the ranger's 86 to 90 frames per second on the owner's laptop at 2560x1600. Steps are in `art/characters/jericho/game/README.md`. Awaiting the owner's test. After the owner's first look (27 December 2026): the scarf no longer tears (gold stitching had been left pinned to his back), every finger and thumb has its own joints and his hands hang half open (`open_hands`), and the pencil lines are much fainter (`pencil`). Known limits: his talk expression is not used yet, and cloth may clip into the legs in fast moves. Ideas next: his own idle pose, talking, sitting, and holding a gun when the owner wants it.
- Character kit (27 December 2026): "make this character" plus a picture now follows the `new-character` skill. The picture is redrawn from four sides in Gemini (the owner prefers it to a local model), then `tools/character_kit/make.py` sculpts, gives a built face, paints, rigs and puts the character in the Tab menu. Proven on two figures. Untested: women, long hair, dresses, heavy armor. Known limits: fused fingers move as a mitt, small specks can show where thin cloth layers cross. The first real new character is the next test.
- Speed work on 27 December 2026, at the owner's request, so friends with weaker PCs can play. On a Ryzen 5 3600 with a Radeon RX 5700 XT at 2560x1440 (Direct3D 12), the valley went from Low 215, Medium 91, High 59 to Low 249, Medium 123, High 92 frames per second. Sun shadows now have one fixed softness (4.5 ms saved on High), distant grass has one triangle per blade, and the far forest is split into patches. Side-by-side pictures looked the same.
- Riley's speed work was merged on 27 December 2026. On the owner's laptop (RTX 5060) the valley went from Low 224, Medium 93, High 61 to Low 252, Medium 108, High 77. On that laptop's built-in graphics chip it barely helped (at worst Low 39, Medium 17, High 11), but everyone in the owner's group has a dedicated graphics card, so no "Very Low" setting is planned.
- The owner reports that a friend can now run High with no issues.
- Real materials (27 December 2026), asked for by the owner, who found the painterly streaks overdone and everything alike. Rock, worn stone, earth, turf, pebbles and bark now have their own patterns, bumps, shine and hollows on every map, made with Material Maker (`tools/material_kit`). The ground blends turf, bare earth, pebbles and rock. The full-screen paint effect dropped from 0.75 to 0.3 and streaks are nearly gone. Shapes and positions are unchanged (checked on the valley, cave and The Waking). On the owner's laptop the valley runs at Low 273, Medium 123, High 86. On branch `real-materials`, awaiting the owner's look.
- New map, `undercity`, asked for by the owner: slums under a giant steel plate, in the spirit of Final Fantasy VII and Devil May Cry. The owner found the first version's neon signs too loud and wanted a thrown-together settlement, so homes are now mismatched sheets, boards, containers and tarps, lit by bulbs, lamps and barrel fires. It has its own physically based scrap material with roughness maps (`make_roughness_maps.gd`), reflection probes, puddles, repeated props drawn as copies, ash, sparks and drips. Three buildings can be entered (`undercity_buildings.gd`, on the level `PLOTS` in `undercity_land.gd`): a garage with three cars, an engineering workshop, and an inn with a common room, a kitchen and three bedrooms. On High 70 frames per second at worst in and around them (Radeon RX 5700 XT). `turning.gd` fails at the start, probably because poles and fires cross the measured spot. On branch `undercity-map`, not committed at the owner's request, awaiting the owner's look. Its `scrap_builder.gd` could serve step 3, the library of pieces.
- New map, `the_waking`, asked for by the owner: "horrors beyond my comprehension". A black island in a black sea, built with the kit plus its own shaders. You start in a ribcage; when you walk out of it (or after `asleep_for` seconds) the hill to the north opens one vast eye that follows you, and every other eye opens too. 80 stone worshippers turn toward you, only while out of view (`waking_crowd.gd`). Also a beating heart with veins (west), a mouth in the ground (east), a hole that bends the view (north altar), a hand on the north-west edge, arms from the sea and a giant wader (`waking_strider.gd`). It hangs its own sky in front of the mood's (`dome.gdshader`), tinted by the mood. At worst 289, 123 and 90 frames per second on Low, Medium and High (Radeon RX 5700 XT). Map check, the smoke test's maps part and `turning.gd` pass. On branch `the-waking-map`, awaiting the owner's look.
- Windows (27 December 2026), a design rule from the owner: windows of closed buildings show a painted room inside (homes with curtains, stores, workshops, empty ruins) that shifts as you walk past, and buildings people can enter have true glass. Each map says how dusty, broken, boarded up, frosted or mossy its windows are, and snow, frost and rain come with the weather. Only the undercity has buildings so far, so it is the only map that shows them: homes, the train, the inn and the workshop. The coming library of pieces (step 3) should use them. Awaiting the owner's look.
- The owner asked about six tools (27 December 2026). Material Maker and Jolt are already in use. Terrain3D: only if the owner wants to sculpt land by hand or have huge maps. Effekseer: compare one spell with Godot's own particles when magic effects come up. Wicked Engine and Ozz-animation: skip. Agreed order: materials, then the library of pieces, then better light. Custom animations wait until later: reuse and adjust clips, pose small moves in Blender, and start big moves from video of a real person.
- New materials (27 December 2026), on branch `more-materials`: the old and new shaders ran equally fast back to back (High 35 and 36). Measured later with the game closed: see the water's edge below.
- The map check and the smoke test now fail on any error in the project's own files (`tests/error_watch.gd`). Before this, a map that could not load was skipped and counted as a pass. Known and not fixed: in the game itself, choosing a broken map leaves it stuck on "Loading".
- Water's edge (27 December 2026), a design rule from the owner: on every map with a river, the water creeps up the bank and slips back, small waves break into thin foam, and banks, stones and cliffs beside it are dark, shiny and free of snow. After the owner's first look, a reddish line that chased the water was removed, the ground was made darkest at and under the water, and banks became fine soil instead of sharp pebbles (every map's bare earth is finer too). With the game closed, the owner's laptop runs the valley at Low 253, Medium 111, High 77, and High 80 in the river. Not covered: the far lakes, the sea of The Waking and the undercity's puddles, which have their own shaders. Awaiting the owner's look.
- Version 1.4 was published on 27 December 2026: everything since Jericho's first model. Patch notes are in `CHANGELOG.md`; add new changes there under a new version. The version is also marked in Git as `v1.4`.
- Models for the FF7-style campaign (27 December 2026): the owner is searching for these themselves and wants free ones only. Keep for later, not in the game yet and not downloaded: the hand-painted security bot, which the owner loves (P.U.C. security bot #7 by goukagouken, CC BY, https://sketchfab.com/3d-models/none-ee0a6da142b94d2bbf1d65526bec3d3e), and a backpack radio they like (Steampunk Radio by LochG, CC BY, https://sketchfab.com/3d-models/none-b1e6be606c934e949e548ebb06e98d29). Both need credit in `ASSETS.md` when added. The security bot is the best guide to the style they want.
- Military walker (27 December 2026): made from scratch in Blender by script, which suits machines but not people. The owner gave Metal Gear REX as a reference; ours is an original design (one long field gun, a radio set with a loop aerial and whips). Stage 1, the gray shape, is in `art/characters/walker/` (`make_walker.py`, `preview.jpg`), awaiting the owner's verdict. The owner found the first version too bipedal and slim, with a neck; the second has digitigrade legs with a high hock, a much wider hull and a giant hinged jaw. After approval: detail, then flat muted paint like the security bot, then a walk and the undercity. Each part already hangs from the joint that moves it.
- Change of direction (27 December 2026): the owner did not love the models made in Blender by script, so stop making them that way. The walker is parked. The focus is people, props and cars, probably from Unity Asset Store packs the owner picks. Store packs may be used in Godot but never put in the public GitHub project, so they need a folder Git ignores, and they must not be fed to image or 3D AI tools.
- Motorcycle (27 December 2026): the owner then asked for one more try in Blender, high-poly and through a live connection (MCP). `art/models/bike/` holds an original worn roadster, no real brand: `bike.blend`, `preview.jpg`, and the scripts that build it in order (`a_rolling.py`, `b_engine.py`, `c_controls.py`, `d_paint.py`, with `kit.py`; `studio.py` takes the pictures). About 510,000 triangles. After the first look the owner asked for a shorter engine, a lower body and higher bars; that version awaits their verdict. Not in the game: it first needs a lighter copy with its wear baked into pictures. The connection is Blender Lab's official add-on plus its connector in the owner's `blender-mcp` user folder; `.mcp.json` is kept out of Git because its path is personal.

## Start here in a new chat
The owner decided on 27 December 2026 to build things that serve every map, not only the valley. Do not fine-tune the valley unless something is broken.
The owner was delighted that a new map takes about 100 lines, and wants other people to bring the project to their own Claude Code and make maps quickly and easily. Keep that guide working.
1. Ask what the owner thinks of the cave, the sunken grove and the firelight, and fix what they dislike.
2. Then build step 3 below, the library of pieces. Add each piece to the `new-map` guide.
3. Still waiting for the owner's verdict, if they want to give one: undergrowth, softer shadows on High, river water, reshaped cliffs, waterfall, and how the ranger looks and moves.
4. If High needs speed, run `tests/cost.gd` to see what each effect costs. The biggest left are grass and the paint pass (about 2 ms each), reflections (1.4 ms), four shadow splits instead of two (1.3 ms) and 4x instead of 2x MSAA (1 ms). Reflections are drawn whenever any part of the river within 110 m is on screen, even behind hills.

Not yet looked at by anyone: the long fall over the northern cliff, and the new rock and river in rain, snow and at night.

## The order of work: a system for many maps
Build one item at a time, test and commit it, then let the owner look at it in the game. Do not send pictures.

### 1. Shared map kit (built, awaiting the owner's test)
- [x] Every map answers the same questions about its land, and the ground, cliffs, river, grass, trees and undergrowth build from those
- [x] The valley moved onto the kit, with all 859 of its objects checked to be the same as before
- [x] A plain second map, the moor, and buttons in the Tab menu to change maps

### 2. Lighting for any place (built, awaiting the owner's test)
- [x] Each map says whether it is outdoors, sheltered or underground, which decides sun, sky light, weather, birds and fog heights
- [x] Reusable torches, campfires, lanterns, crystals and shafts of light with flicker and drifting sparks, and a limit on how many cast shadows
- [x] Cave ceilings with stalactites, a plain test cave, and a sheltered sunken grove
- [x] For other people's Claude Code: a `new-map` guide, a map starter, a checker, a picture sheet and a `README.md`. Tried in a fresh copy: the sunken grove was made there by following the guide
- [x] Owner's report: the light jumped when the camera turned. Cliff shadows now stay put (`SHADOW_REACH`), checked by `tests/turning.gd`

### 3. A library of pieces
- [ ] Walls, arches, pillars, stairs and floors with the same scale, paint and solidity, and settings for moss, ivy, carvings and wear. Take the arch, blocks and pillars from `valley_ruins.gd`
- [ ] Trees, pines, dead trees, rocks and path stones from the nature pack; ask whether they replace the hand-made trees

### 4. A real second map
- [ ] A full-size ruin or cave lit by torches and shafts of light, using only the kit and the pieces from step 3

### 5. Combat grid data for every map
- [ ] Walkable, height and cover, from `MapLand.height_at` and `can_stand`

### 6. The next level of looks (chosen with the owner, one at a time)
- [x] Materials: stone, rock, earth, turf, pebbles, bark
- [x] Grass that belongs to the ground: soft turf without drawn blades, curved clumps in four kinds, no random brown patches (awaiting the owner's look)
- [x] Grass density: `lushness` per map, three times as thick near the camera, thinning into flat turf by 70 m, grown in squares around the camera. On the owner's laptop the valley went from Low 273, Medium 123, High 86 to Low 279, Medium 116, High 79 (awaiting the owner's look)
- [ ] The same thinning for bushes, ferns and flowers, gathered in thickets
- [ ] For multiplayer: grass bends for one character only (`grass_press`). It needs a short list of the nearest feet
- [x] Parallax depth close up on pebbles, earth, rock and stone (awaiting the owner's look)
- [x] Far scenery on every open map: painted woods, towns with lit windows, castles, a last ring of peaks, and distant ground that looks like windy meadow. With parallax, the valley runs at Low 262, Medium 112, High 81 (awaiting the owner's look)
- [x] More materials: wood, planks, metal with rust, cloth, bone (awaiting the owner's look). Seen in the moor's new camp, on torches, lanterns and window frames, and on the ribs, claws and teeth of The Waking. The undercity still has its own scrap material, which could move here
- [ ] Ground that tells a story: worn paths, mud, earth under trees, stones around rocks
- [ ] Light: Godot 4.8 contact shadows and colored ambient occlusion, cheap bounced light (SSIL, about 0.5 ms). Full global illumination (SDFGI, about 1 to 2 ms) looks lovely in the cave and undercity but turns shade nearly black, so moods need retuning
- [ ] Distant lakes and seas: real waves, glitter, shore foam
- [ ] Tree and leaf shapes, which still look simplest
- [ ] Effects: magic, smoke, embers

## Later: works on every map, but can wait
- Smooth time of day (dawn to night), not only four fixed moods
- Sound: wind, water, birds, night insects, rain and thunder that follow the mood. Needs freely licensed recordings: show options and licenses before downloading
- For the DM: photo mode, free-flying camera, slow establishing shots, background blur

## Done before this order
- Weather and living air (approved): rain, storm, snow, fog, wet and snowy surfaces, leaves, birds, fireflies, god rays
- Close-up beauty (built, awaiting the owner's test): cliffs, waterfall, pool, river, undergrowth

## After that
- Milestone 2: play together
- Characters: female ranger, peasants, more outfit colors, feet that follow slopes, less foot slip when walking

## Known rough spots
- A friend's Radeon RX 5700 XT (Windows 11) times out when the game opens. Cause not known. `Play safely.bat` (Direct3D 12, Low, windowed) is the first thing to try. It now finds Godot in the main folder too, and on an RX 5700 XT it opened and ran for 300 frames without errors. Under Direct3D 12 on that card the speed tests also hung the graphics card several times (Windows Error Reporting, LiveKernelEvent 141), always on Medium. It was not tied to edge smoothing, reflections or changing quality. It has not happened since the speed work, in the same tests, but the cause is not known, so watch for it. The owner has since reported that a friend plays on High with no issues
- The sunken grove runs slower on High than the other maps (56 frames per second at worst, from 79) since cliff shadows are always drawn
- The kit's rivers always run from south to north, and there is only one per map. Still ponds and lakes that characters can wade in are not possible yet
- The kit builds landscapes and caves. Built rooms and halls need step 3
- The project has only been tried on the owner's Windows computer
- The project itself has no license yet. Its downloaded models are CC0
- Changing maps freezes the game for a second or three, with a "Loading" message. The fade and shared travel come in milestone 3
- The ranger's feet slip slightly when walking
- His face is simple up close, and his boots do not tilt on slopes
- The cliff rock is kept smoother near the foot, so it never covers the character
- Flowers and grass can poke through the boulders around the pool
- Bushes are not solid: the character walks through them and they lean aside. They and the other small plants are not reflected in the river
- Loading takes about 2.5 to 3 seconds, up from 1 before the cliffs and river
- Rain and snow fall through tree canopies and the arch
- Reflections leave out grass, pebbles, spray and falling weather, and are off on Low. The brook above the waterfall and the far lakes only mirror the sky color
- Sun shafts are not drawn over the river, because its water is drawn after the paint pass
- The stream does not freeze in snow, and storms are silent until sound is added
- On Low quality there are no fog banks, only thicker haze
