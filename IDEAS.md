# Ideas to dive into

Collected on 31 December 2026 from talks with the owner. **Nothing here is approved or built yet.** Pick one by its number, for example "do A1".
When one is chosen, move it to `ROADMAP.md`; when one is dropped, say why here, so it does not come back.

The goal behind all of them: a DM can make a new map that is vivid and detailed, near and far, without low-quality work showing. Work on the system, not on single maps. Granvale is the only current map that matters. The visual target is Breath of the Wild for the world and Honkai Star Rail for named characters.

**How sure:** findings marked *(code)* were read in the project. Those marked *(guess)* need a look in the game first. Remarks about other games are from general knowledge, not measured. The game was not run while this list was made.

**Size:** S is a small change to shared code, M a new shared part, L several sessions.

## Questions waiting for the owner
1. What bothers you most when you play, and which small detail is missing here?
2. Edges of buildings: worn and dirty everywhere, or clean trim and neat seams on wealthy and futuristic ones? (Suggested: the second.)
3. Shading of buildings: calm and softly shaded, as in Breath of the Wild, or clear steps as on characters? (Suggested: the first.)

## Suggested order
A1, C1, C2, A2, B1, B2, C3, then the rest. A1, C1 and C2 are small and touch every new map.

---

## A. Backgrounds

**A1. Distance bands and mist (S).** Near is properly modeled, the middle has good shapes sunk in mist, far is only silhouettes in 3 or 4 clear steps of color.
- Found *(code)*: in golden hour a thing 1 km away is only about 18% faded by the air (`veil` in `far_air.gdshaderinc`, `far_air` in `atmosphere.gd`), so simple models from about 330 m on stand nearly bare. The extra valley haze starts at 900 m. `mist_before` in `finish.gdshader` does lay thinner mist from 26 m on, but only low over the ground, and the Mist slider at 0 turns it off.
- Do: a curve that thickens quickly between 300 and 1200 m and then levels off, in steps; feet of everything far away sunk in mist; a minimum that the Mist slider cannot remove. Change `veil` and the fog in `Atmosphere` together.
- Done when: no far model shows its edges or its foot, in all four moods, and mountains still stand out in layers.

**A2. No exposed cut-outs (M).** Flat towns and castles may stand from 420 m *(code: `_settle` in `map_vistas.gd`)*, and maps without `far_land` also get flat woods.
- Do: push them beyond 1700 m or replace them with modeled silhouettes; give every far piece a nearest distance it may be seen from, which the kit enforces.

**A3. Hills with something on them (M).** Between forests, only hedges, copses and single trees are placed *(code)*, and only with `open_country` on.
- Do: rules for rock outcrops, ruins, roads and tracks, lone giant trees, farms with smoke, standing stones, cloud shadows. Each asks the land where it belongs. Dry lands need their own list.

**A4. Composed landmarks (M).** The city's spot is chosen for visibility and level ground *(code)*, not for the picture.
- Do: each main view gets one hero shape, one lesser shape and a calm gap, all with different outlines. Judge them as plain black shapes.

**A5. Granvale's background becomes part of the kit (M).** Its city, plain, airships and far train are written by hand in `granvale.gd` *(code)*.
- Do: move them into shared parts with settings, without changing how Granvale looks (`map_compare`).

**A6. More kinds of land (M each).** Only alps, highland, lakeland and badlands exist. Coast, swamp, frozen north, volcano; perhaps floating islands.

## B. Detail up close

**B1. Edge strips on buildings, automatic (M).** Our own Blender script instead of a plugin: the town sets are built by scripts without a window, so a tool used by hand (such as DECALmachine) does not fit.
- Do: find edges and sort them (outer corner, inner corner, wall foot, roof edge, joint of two materials); lay thin strips from one shared picture; choose by material: chipped corners and lost mortar on brick and stone, rivets, weld seams, bare edges and rust on metal, cracks on plaster, soot and damp in inner corners. Vary by wealth, age and place, on about a third of the edges, with gaps.
- Timber has worn corners and plaster flakes already, so metal, brick and stone gain most.
- Test first: strips must not get black outlines (`finish.gdshader`). They fade out by about 40 m. Leave Granvale's `vehicles` and `wreckage` alone.
- Trial: one steam slum house with strips beside one without.

**B2. The dressing step (L).** Every object says what it is: heavy, wet, hot, old, often used. The kit then adds the right dirt, plants, stains and light. This is roadmap item 4, "Ground and age that know why", made general.
- Contact: rocks, walls and posts gather taller grass, dirt, pebbles and a soft dark edge *(guess: things look dropped onto the ground)*.
- Causes: soot from engines, rust below leaks, mud where people walk, moss where it is damp, posters where crowds pass.

**B3. Plants in thickets (M).** Thickets, clearings and a few strays instead of an equal spread; thinning with distance as grass does.

**B4. Fewer visible copies (S to M).** Neighbors differ in shape, lean and wear, not only in color *(guess)*. Add a check that warns about identical pieces side by side.

**B5. More interesting building shapes (M).** Overhangs, recesses, uneven rooflines. Strips do not save a boring shape.

**B6. Rooms and people that fit the style (L).** Furniture is the same wood everywhere, only ground floors can be entered, and people wear old-world clothes *(roadmap)*. The pieces of small scenes are still boxes made in code.

**B7. Movement at several distances (M).** Every view has something slow near, in the middle and far: grass, cloth, smoke, birds, a train.

## C. Cel shading

**What we have** *(code)*. Three kinds of light in one picture:
- **Characters** (`ink_surface.gdshaderinc`): one crisp shadow in a richer tone, drawn face shadows, outlines in each part's own color, a band of shine in the hair.
- **Nature** (`graphic_light.gdshaderinc`): shade, middle and bright tone, with a shade color of its own.
- **Buildings, ground and props** (`paint_light.gdshaderinc`): two steps, but 35% smooth light is mixed in and every bump changes the light, plus realistic shine. The steps nearly drown in it.
Then `finish.gdshader` dabs the whole picture together and draws lines by depth and direction.

**Why it falls short.** The techniques are mostly the right ones. What is missing is control: in those games somebody decides the color, place and edge of each shadow, while ours come from one formula.

**C1. Shade with a color of its own on buildings (S).** Characters and nature have one; buildings only get the sky's light in the shade, so they turn gray or blue.
- Do: a richer, slightly shifted shade tone for each material (warm for brick, teal for copper), as `shade_tint` does for characters. Settings on `PaintKit` and in `grunge.gdshader`.

**C2. Calm big surfaces (S).** Let bumps show mostly at the border of light and shade and in highlights, and fade them on fully lit and fully shaded sides and with distance. Then the big shape reads first. Keep the materials: the owner wants rich buildings.
- Settings to try in `paint_light.gdshaderinc`: the 0.35 of smooth light and the strength of `bumped - facing`.

**C3. Color ramps for characters (M).** Star Rail style games paint a small strip of colors for each material: lit, border, shade, deep shade. Ours has one shadow tint for a whole character, plus one for skin.
- Do: ramps for skin, hair, cloth, leather and metal, with a thin warm border between light and shade, and a second, deeper tone below chin, arms and coat. One ramp picture shared by everyone, with a row for each material.

**C4. Rim light of even width (M).** Ours grows from the angle of the surface, so it is wide on flat parts and missing on others. Compare the depth next to each spot instead: that gives a clean line of the same width along the outline. Use one rule for characters, buildings, trees and grass, strongest against the sun.

**C5. Designed shadows on characters (M).** The world's shadows fall on bodies as they come, with rough or crawling edges *(guess)*. Do: a soft step when a whole character walks into shade, and clean drawn shadows for hair on face, chin on neck and coat on legs.

**C6. Outlines with a hand behind them (S to M).** Lines have one width all over. Make them thinner at tips, eyes and fingers and thicker below and on the outside. Fewer inner lines on buildings, with one color family for each mood instead of one fixed purple brown.

**C7. One color family for each mood (S).** In the golden Zelda picture nearly everything is gold with small dark accents. Let each mood pull light, shade, haze and outlines toward one family, and keep characters slightly brighter and purer so they stand out.

**C8. Cleaner paint on characters (L).** No shader hides blurred colors from sculpts. Flat color areas, sharp borders and drawn details matter as much as the light. Character work is paused, so later.

**How to judge:** one house, one tree and one character side by side in the same light, first in gray only. If the big shapes do not read in gray, color will not help.

## D. The system for DMs

**D1. Starting points up to date (S).** Hillfold, which the `new-map` guide calls the best start for a village, lacks `broken_rock` and ledges; Crossroads lacks nearly the whole new look *(code)*.

**D2. A view check (M).** Extend `map_check` or `map_pictures`: warn about bare hills, exposed simple models, missing landmarks, muddy colors and a weak first view.

**D3. Recipes instead of settings (M).** A map has more than 70 settings and its surroundings more than 50 *(code)*. A DM picks land, people, history and mood, and those set the rest.

**D4. A "New map" screen in the game (L).** Last, because it can only be as good as the rules below it.

## E. Light and water (from the roadmap, still open)
**E1.** Signs, furnaces and windows color the walls and ground near them (M).
**E2.** Rivers in any direction, several on a map, rivers that reach lakes (L).
**E3.** Waves and glitter on far lakes (M).
