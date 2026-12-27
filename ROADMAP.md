# Roadmap: where we are and what comes next

Read this with `SPEC.md` (the full vision) and `CLAUDE.md` (how the project works).
Update it at the end of every session: tick what is done, note what the owner said.

## Where we are (27 December 2026)
- The owner chose to stay with Godot and picked the painterly style.
- Built: one valley map with a vast backdrop, four moods, the Tab look menu, three quality levels, and an animated hooded ranger.
- The owner wants the world and graphics improved before more character work, and does not want mechanics such as a free camera for now.
- Group 1 (weather and living air) is done and approved by the owner. It needed no downloads.
- Group 2 has begun. The owner found the first cliffs too terraced, so they were reshaped into buttresses and rough chunks. The waterfall, pool and river are built too. All await the owner's test. Undergrowth is next.
- The owner said the river looked like a flat floor and ignored the player. It was rebuilt: see-through water, visible currents, and rings and splashes around characters. The owner mostly likes it, but wanted moving characters to push a wave ahead of them instead of leaving rings behind. That bow wave is built, awaiting the owner's test.
- The owner asked for planar reflections, bloom and color grading. All three are built. The owner found the moon a fireball and the runes blinding up close but dull from afar; the moon now has a painted face and the runes glow evenly at any distance. Awaiting the owner's test.
- Fixed at the owner's request: flowers no longer stretch into rings underfoot, and grass springs back when the character jumps.
- The owner prefers to open the game and look, rather than be sent pictures.
- The owner has not yet given a verdict on how the ranger looks and moves.
- Speed on the owner's laptop (RTX 5060, 2560x1600 full screen) with the cliffs and new river built: Low 276, Medium 113, High 63 frames per second, High 66 to 68 in fog, rain, storm and snow, and High 66 in the river (measured with the game closed, reflections included). Keep High above 60: there is little room left, so win some speed back before or while adding undergrowth.
- Not yet tried on any other computer.

## Start here in a new chat
1. Ask what the owner thinks of the new river water, the reshaped cliffs and the waterfall, unless they have already said. Fix what they dislike first, and mark the items below as approved once they are happy.
2. If High needs speed, first lower `directional_shadow_max_distance` of `_mirror_sun` or turn its shadows off (about 1 ms per frame). Reflections are drawn whenever any part of the river within 110 m is on screen, even behind hills.
3. Then build the undergrowth, the next item in group 2. The owner may download the free Quaternius Stylized Nature MegaKit (check that it is CC0) to their Downloads folder for this.

Not yet looked at by anyone: the long fall over the northern cliff, and the new rock and river in rain, snow and at night.

## World and graphics: suggested order
Build one item at a time, test and commit it, then let the owner look at it in the game. Do not send pictures.

### 1. Weather and living air (done, approved)
- [x] Rain, storm with lightning, snow, and drifting fog banks, as choices separate from mood
- [x] Wet look on ground and stone during rain, with puddles and ripples; snow settles on everything
- [x] Leaves on the wind, birds in the distance, fireflies at night
- [x] Stronger god rays through the arch and trees

### 2. Close-up beauty
- [x] Cliff walls: buttresses, cracks, moss and hanging ivy (built, awaiting the owner's test)
- [x] Waterfall, pool and river: spray, mist, foam, stones and pebbly banks (built, awaiting the owner's test)
- [ ] Undergrowth: bushes, ferns, mushrooms, fallen logs, more flower types
- [ ] Ruins: moss, ivy, carved patterns, worn edges

### 3. Light and magic
- [ ] Torches, campfires and lanterns with flickering light, most useful at night
- [ ] Stronger rune and magic glow with drifting sparks
- [ ] Smooth time of day (dawn to night), not only four fixed moods

### 4. Sound
- [ ] Wind, water, birds, night insects, rain and thunder that follow the mood
- [ ] Needs freely licensed recordings: show options and licenses before downloading

### 5. Cinematic tools for the DM
- [ ] Hide-everything photo mode and a free-flying camera
- [ ] Slow establishing shots, such as a sweep over the valley when players arrive
- [ ] Background blur for close-ups

### 6. A second place with a different feel
- [ ] A ruin interior or cave lit by torches and shafts of light
- [ ] Turn the reusable parts of the valley into a shared kit (cliffs, trees, ruins, water)
- [ ] This also prepares milestone 3 (travel) and milestone 7 (maps from descriptions)

## After that
- Finish milestone 1: hidden combat grid data for the valley
- Milestone 2: play together
- Characters: female ranger, peasants, more outfit colors, feet that follow slopes, less foot slip when walking

## Known rough spots
- The ranger's feet slip slightly when walking
- His face is simple up close, and his boots do not tilt on slopes
- The cliff rock is kept smoother near the foot, so it never covers the character
- Flowers and grass can poke through the boulders around the pool
- Loading takes about 2.5 to 3 seconds, up from 1 before the cliffs and river
- Rain and snow fall through tree canopies and the arch
- Reflections leave out grass, pebbles, spray and falling weather, and are off on Low. The brook above the waterfall and the far lakes only mirror the sky color
- Sun shafts are not drawn over the river, because its water is drawn after the paint pass
- The stream does not freeze in snow, and storms are silent until group 4 (sound)
- On Low quality there are no fog banks, only thicker haze
