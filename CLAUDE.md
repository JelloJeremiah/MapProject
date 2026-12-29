# 3D Tabletop

Read `SPEC.md` for the full spec and `ROADMAP.md` for the current status and next steps. Update `ROADMAP.md` before a session ends. The owner does not code: explain in plain language with exact clicks.

## Guiding goal (from the owner)
This is a beautiful visual aid for a TTRPG the table runs itself, more than a game. Looks, atmosphere and animation come first; tight controls and game mechanics come second. Movement should be slow and scenic, but not sluggish. Maps should look vast even when the play area is modest.

## Current milestone
The owner wants work that serves every map, not only the valley, in the order given in `ROADMAP.md`, before more character work.

**Milestone 1: Walk around.** Style chosen by the owner: painterly (soft color bands, thin outlines, brushed surfaces, rich atmosphere). Steps, each tested by the owner before the next:
1. Moving around (done; owner asked for a slower pace)
2. Beauty test: painterly look, vast scenery, moods, look menu, Low/Medium/High (done; owner approved it and chose to stay with Godot)
3. The character: Quaternius hooded ranger (built, awaiting the owner's test)
4. Hidden combat grid data for the map (walkable, height, cover), from `MapLand.height_at` and `can_stand`

## Making a map
Use the `new-map` skill (`.claude/skills/new-map/SKILL.md`). It covers the whole job and touches only `maps/<name>/`. Other people use this project with their own Claude Code to make maps, so keep that guide, `README.md`, `tools/new_map.gd` and `tests/map_check.gd` correct whenever the kit changes. The notes about "the owner" below describe the project's owner, who may not be the person asking.

## Making a character
Use the `new-character` skill (`.claude/skills/new-character/SKILL.md`) for any character art. `tools/character_kit/make.py` does the work, and `scripts/ink_character.gd` runs the result in the game. Others use it too, so keep the skill, `SETUP.md` and `README.md` correct when the kit changes. The skill holds the one route that worked, and `DEAD_ENDS.md` beside it what was tried and dropped: do not go back to those, and add a line there whenever something is thrown away. Keep names of private characters out of all of them.

## The map kit
- `scripts/map_kit/` builds any map. A map is a folder with a `GameMap` (settings, landmarks) and a `MapLand` (the shape of the land). `maps/moor` (open sky), `sunken_grove` (sheltered) and `cave` (underground) are small examples to copy.
- `MapLand` answers the questions everything else asks: `height_at`, `edge_distance`, `from_drop`, `wall_at`, `from_water`, `color_at`. Builders must ask these and never name a particular map.
- `GameMap._ready` sets the order: ground, lakes, river, cliffs, ceiling, landmarks and lights, foliage, undergrowth. Maps fill in `_make_land` and `_build_landmarks`. `_lay_cliffs` follows the map's edges by itself (`MapLand.trace`); only the valley overrides it.
- A map's `Surroundings` (`surroundings/*.tres`) say how much sun, sky, weather and life reaches it. In `Atmosphere`, `_air` is the chosen weather and `_felt` is what gets in.
- `map_buildings.gd` and `map_building.gd` make buildings people can enter, with any number of floors (see `maps/crossroads`). Land has one height per place, so upper floors are solid pieces that `height_at` knows nothing about. `map_door.gd` is a door in the group `interactable`. A map can dress the kit in its own look by extending `MapBuilding` and passing it to `buildings.add`: `maps/undercity/scrap_house.gd` nails scrap over the same walls, floors and stairs.
- `sheltered` in `paint_surface.gdshaderinc` keeps things dry: 1 indoors, 2 close under a roof, where sunlight would leak through. `WeatherEffects` keeps falling rain and snow out of the four nearest buildings (`dry_space`).
- `map_lights.gd` builds every torch, fire, lantern, crystal and shaft. Only the nearest 4 (High), 2 (Medium) or 0 (Low) cast shadows. Lights flicker in brightness and never move, so their shadows stay cheap.
- Additive sprites such as halos need `fog_disabled`, or fog shows their square edges.
- `map_vistas.gd` fills the far land with flat painted cut-outs facing the map: woods, towns, castles and a last ring of peaks. They are solid shapes, never see-through pictures, and cast no shadows. Towns are placed where they can be seen, and `Atmosphere` lights their windows when a mood has stars. New kinds of far scenery belong there.
- Windows (a rule from the owner): never a flat glowing or dark box. Buildings nobody can enter use `windows.add_window`, a painted room that shifts as you walk past and becomes a plain glow beyond 32 m. Buildings people can enter use `windows.add_clear_window`, true glass in a real hole in the wall. Windows too far away to ever approach can stay simple.
- Water's edge (a rule from the owner): water never just stops against land. It laps softly, and whatever it touches looks soaked. `MapShore` bakes `MapLand.water_level`, `from_water` and `has_water` into `shore_map`, which every shader can read through `shaders/shore.gdshaderinc`: `lap_at` moves the waterline and `shore_at` says how wet a place is. Everything made with `PaintKit` gets wet by itself. New kinds of water must answer those three questions and use `lap_at`, and new shaders for solid things near water should use `shore_at`. Wet ground is darkest under the water and at its edge, and dries upward. Nothing on the land may follow the moving waterline, or it looks like a colored line chasing the water.
- `map_windows.gd` builds them and `window.gdshaderinc` holds the glass. A map's Windows settings (`lit_windows`, `window_dust`, `broken_windows`, `boarded_windows`, `window_frost`, `window_moss`) must suit the place, and `wear` adjusts one building. Weather adds snow, frost and drops by itself, and `Atmosphere` lights more lamps as it gets dark.
- `RiverCourse` says where a river runs, `keep_clear` keeps growth off places, `add_fence` stops falls, and `MapColors` (.tres) holds a map's colors.
- The Tab menu lists every folder in `maps/` that holds a scene of the same name.
- Before changing the kit, record the valley with `map_compare.gd`, and check it afterward.

## Real materials
- The owner found the old brush streaks overdone: everything looked the same. The style is now painterly color on real materials. Never give a surface only a flat color or streaks.
- `PaintKit.paint(color, PaintKit.Surface.STONE)` says what a thing is made of: `ROCK`, `STONE` (worked, worn), `EARTH`, `TURF`, `PEBBLES`, `BARK`, `WOOD`, `PLANKS`, `METAL`, `CLOTH`, `BONE`. `PLAIN` is only for small or odd things. Use `PaintKit.metal(color, rust)` for metal.
- `PaintKit.Grain` X, Y or Z makes a pattern follow the thing instead of the world (`grain_axis`), for boards, beams, doors and anything that turns. The pattern stays put on things that turn in place, but slides on things that travel.
- The pictures in `art/materials/` are made by `tools/material_kit` (see its README). `surface.png` holds height, roughness, tint and openness, `bumps.png` the bumps, one layer per material.
- `skin_at` in `paint_surface.gdshaderinc` wraps a material around a thing from three sides. Cliffs (`crag`) use the rock twice, huge and fine.
- Bumps go in `bumpy_normal` and roughness in `roughness_here`, not NORMAL and ROUGHNESS: `finish.gdshader` reads those two to place outlines.
- Only one thing may draw blades of grass at any spot: the 3D grass. The turf material is soft moss and soil, never blades. Grass takes the ground's exact color and slope at its root (`MapGrass._grow`), so the two belong together.
- No random patches of bare earth. Earth shows only where `keep_bare` or a map's `ground_mix` asks for it, and melts into the grass (`bareness`).
- Parallax (`deeper_place`) gives materials real-looking depth within 14 m: 12 steps on High, 6 on Medium, none on Low. `SURFACE_RELIEF` is each material's depth. Turf has none, because grass hides it.
- `shaders/depth.gdshaderinc` holds that depth for every shader: `sink_into` looks into hollows and `sun_into` lets the sun shade them (High only). A shader says how to read its heights in `height_in`, then includes it. New shaders for walls must use it. Walls of the building kit are deeper than the same material elsewhere (`WALL_RELIEF` in `map_building.gd`, `relief_scale` in the shader). Granvale's depths are `RELIEF` in `grunge.gdshader`, with heights in `grunge_heights.png` from `art/models/granvale/textures.py` (add the word `heights` to make only that picture; no Photoshop needed).
- Fabric: `PaintKit.fabric(color, PaintKit.Fabric.WOOL)` makes cloth of real threads: `LINEN` (what plain `CLOTH` becomes), `CANVAS`, `TWILL`, `WOOL`, `KNIT`, `SATIN`. `tools/material_kit/make_fabrics.py` weaves them into `art/materials/fabric.png` (4 seconds). `shaders/fabric.gdshaderinc` holds how thick, shiny and fuzzy each is and the light on them (`cloth_shine`: shine lies across the threads, soft hairs glow at the edges). Maps, scrap tarps, Granvale's canvas and characters' clothes all use it: new shaders for cloth must too. The cloth layer of `surface.png` holds only soft swells and broad streaks; never put sharp creases there, they look like veins in stone.
- Sawn timber: build beams and boards with `Timber.add` (into a SurfaceTool, after `Timber.prepare`) or `Timber.mesh`, round poles with `add_pole` or `pole`, and doors, shutters and table tops with `add_boards`, never as plain boxes or cylinders. Each side then knows its size, and `shaders/timber.gdshaderinc` draws drying cracks along the grain, rings on cut ends and rubbed corners. The building kit, window frames, doors and `ScrapBuilder.box` (with `WOOD`) do this already; Granvale's models carry the same numbers from `_sawn` in `kit.py`. Outlines stay straight. `PaintKit.paint` gives wood a low `rim_amount`, or the bright rim washes the grain off flat sides.
- Wood is never all one dark brown (a rule from the owner): `Timber.kind` picks one of six woods for a whole house, door or lamp post, told from where it stands, and `vary` makes every piece a little different. Painted colors (green, blue, gray) are left alone. Granvale does the same in `_wood` in `kit.py`. In `ScrapBuilder`, only real wood is `WOOD`; brick, concrete, soil and glass are `DULL`, or they get year rings.
- Rebuilding Granvale's `vehicles` or `wreckage` rearranges the tram's shelves and dents the wrecks anew, even with unchanged scripts. Blender ends with exit code 0 even when a script fails: search its log for `Error`.
- Beyond the real grass, the turf paints tufts and the same rolling gusts as `grass.gdshader`. Change both together.
- The ground blends materials by `MapLand.ground_mix` (bare earth, river bank, rock) over the map's `ground_surface`. `bank_surface` says what banks and river beds are made of, soil unless a map asks for something else.
- Sand is opt-in: a ground shader that defines `SAND` before including `paint_surface.gdshaderinc` gets wind ripples and cracked clay from `sand.gdshaderinc` (see `maps/cinder_wells/desert_ground.gdshader`). `MapLand.loose_at` and `clay_at` say where, and `surface_at` gives the height of the drawn ground, between its grid points.
- Soil is granular (a rule from the owner): fine crumbs with shallow bumps, never big or sharp clumps.

## How the look works
- `scripts/atmosphere.gd` applies a `Mood` (`moods/*.tres`) plus the look sliders and graphics quality. It is separate from maps, so any mood works on any map.
- `scripts/weather.gd` (`weather/*.tres`) is chosen separately and adjusts whatever mood is on. `Atmosphere._now` is the mood, `_seen` is the mood after weather.
- `scripts/weather_effects.gd` draws rain, splashes, snow, fog banks and lightning. `scripts/air_life.gd` draws leaves, birds and fireflies. Their pieces are moved by shaders, not by scripts.
- `shaders/weather.gdshaderinc` holds the shared wet and snowy look. New surface shaders should include it.
- `scripts/paint_kit.gd` makes painted materials and simple shapes. Use it for everything in the world.
- `shaders/paint_light.gdshaderinc` is the shared lighting. `finish.gdshader` is the full-screen paint and outline pass. ROUGHNESS 0 marks things that get no inner outlines (grass, leaves, water).
- `map_kit/map_cliffs.gd` lays rocky faces and ivy over smooth walls and drops. They are for looks: people collide with the smooth land, and only the camera collides with the rock (physics layer 2). The `crag` setting in `paint_surface.gdshaderinc` paints the cracks, layers and moss.
- `map_kit/map_river.gd` builds the brook, waterfall, pool, stream and end fall. The map's `RiverCourse` decides where they run. Vertex colors tell `river.gdshader` about depth, foam, the pool and the current. The river is see-through and drawn after the paint pass. `water.gdshader` is only for the far lakes.
- `scripts/water_ripples.gd` makes rings (standing), a bow wave with a V-shaped wake (moving) and splashes for anyone in the group `wades`. It records each path, and `bow_waves` in `river.gdshader` draws the crest along its outer edge.
- `scripts/water_mirror.gd` draws the river's reflections with a second, mirrored camera. Put new small or full-screen effects on layer `WaterMirror.UNREFLECTED`, or they are drawn twice. The ground has a second copy, cut off at the water, on `ONLY_REFLECTED`.
- The sun's `light_angular_distance` stays 0: shadows that blur with distance cost 4.5 ms on High and look the same once painted. `shadow_blur` above 1 pulls shadows away from feet.
- `map_kit/map_grass.gd` grows grass in squares around the camera, on other threads. `GRASS_SHAPES` describes the kinds of tuft, and a map sets only `grass_type` and `lushness`.
- Grass thins with distance: tufts shrink away one by one and the rest widen. `standing` in `grass.gdshader` and `_standing` in `map_grass.gd` must be the same sum.
- Each square grows from the map's seed alone, so every player's computer grows the same grass and nothing about it is sent. Never use an unseeded random number for scenery.
- Grass has no `discard`, and squares beyond `PLAIN_FROM` use a simpler tuft. The far forest is one patch per `FOREST_PATCH` square.
- `SHADOW_REACH` in `atmosphere.gd` is how far toward the sun to look for things that cast shadows. Too short, and a tall cliff's shadow comes and goes as the camera turns.
- Bloom: a mood's `glow` is its strength and `glow_start` how bright a thing must be. Use `PaintKit.glowing` for things that should bloom. Bloom grows with size on screen, so give anything players can walk up to a low `glow_up_close` and a `halo.gdshader` sprite (see `valley_ruins.gd`), and check it from near and far.
- Moods with `stars` have a moon with a painted face, kept too dim to bloom.
- Color grading: a mood's `grade_shadows`, `grade_middle` and `grade_lights`, where middle gray changes nothing. A map's `Surroundings` has the same three plus `saturation`, added on top of any mood.
- The body of `paint.gdshader` is in `paint_surface.gdshaderinc`.
- Grass and flowers bend by `grass_press` (set in `Atmosphere.press_grass`): where feet last touched the ground and how hard. Plants lean from their root, so they never stretch.
- `map_kit/map_undergrowth.gd` places bushes, ferns, flowers, mushrooms and logs around the trees and rocks from `MapFoliage`. Logs are made in code and solid; everything else is drawn in patches by `undergrowth.gdshader`. The pack's vertex colors are baked shading, so each plant's tint travels as custom data instead.
- `assets/nature/` is the whole downloaded pack, ignored by Git and Godot. Add pieces to the lists in `tools/import_nature.gd` and run it to copy them in.
- `art/brush.png` is made by `tools/make_brush_texture.gd`.
## Characters
- Every folder in `characters/` that holds a scene of the same name shows up in the Tab menu. The scene's root extends `CharacterModel`. The game always starts as the ranger (`DEFAULT_CHARACTER` in `main.gd`), and `Player.wear` swaps the model.
- Characters from the kit need no script of their own: `InkCharacter` reads `body.glb` and the pictures from the scene's folder, and swings any bones named like `scarf_1`, `scarf_2`.
- For any other kind of character, override `_make_body` and return a body with the shared skeleton at `Armature/Skeleton3D`. Extra bones are fine. Keep the shared rest rotations, and use `motion_scale` if the hips are higher or lower.
- A character from the kit has ten expressions: `blink`, `talk`, `smirk`, `focus`, `grit`, `brows_up`, `smile`, `joy`, `wink` and `surprise` (those built before 28 December 2026 have the first six). `idle_look` picks the one that comes while standing. Show one for a moment with `_show_look`; never set the blend shapes directly, because `InkCharacter._show_effort` mixes them with the breathing and set brow of running (`effort`).
- Named characters are cel shaded in the manner of Honkai Star Rail and Zenless Zone Zero (the owner's target since 28 December 2026; the ranger is only a stand-in, leave him alone). `cel` on the scene goes from 1 (crisp) to 0 (the old watercolor and pencil). Shadows are not just darker: they get a purer, tinted tone of each color (`shade_tint` in `ink_surface.gdshaderinc`), with less sky light. Each part has an outline in its own deep color (`ink_outline.gdshader`, as `next_pass`).
- `tools/character_kit/finish_head.py` is the last step for every character, also those not made with `make.py`: run it after anything rewrites `body.glb`, then import. It gives the face its planes (`planes` in `character.json`, or `planes.json`), closes the skull, moves things lying on the skin, works out `shade.png` (the shadow of the fringe on the face) and stores light's own normals in TANGENT: clothes without facets, hair as one full shape. `body_unfinished.glb` is what it starts from. `body.glb.import` needs `force_disable_compression=true`, or those normals are spoiled. If the face's planes change, run `face_maps.py` again too. `"planes": {"like": "man"}` starts from a ready-made grown man (`LIKE` in `finish_head.py`), with his own `face_form.png` and `face_light.png`. A man's face is not pushed into shape: `smooth` throws the sculpt's cheeks and jaw away and stretches the smoothest possible surface between the eyes, the lips, the face's edge and one drawn line, `profile` (the side view). The owner rejected planes and hollows pushed into a face as "dented clay", so never add bumps or painted hollows to one. For faces without `smooth`, `outline` is the front view as heights and half widths, and the head is made to match it: change that instead of adding bumps. `make.py face <name>` does all of this and the import, and `make.py heads <name> <pictures>` shows the plain head beside references. `make.py clothes <name>` flattens the smudges of a sculpted outfit (`clean_clothes.py`, taste settings at the top; `undo` reverts; `clothes.json` beside `planes.json` says where cloth is surely black or surely not). `hair.json` (the crown and the tips of the spikes) makes `make.py face` also run `hair_detail.py`: it keeps sculpted hair exactly as it is and adds lock lines with a shaded side, light strokes and thin side locks along the flow from crown to tips. The resting mood is set with `brow_flat`, `brow_down`, `lids` and `mouth_down`. Always judge a head straight from the front and from game distance too: a three-quarter close-up once hid a head like a pear. The owner wants men drawn as in Honkai Star Rail: straight nose, flat cheeks, angular jaw, a long eye with a heavy upper lash and a large iris. Never round cheeks or button eyes. `hair_hue` there cuts hair out of a one-piece sculpt and cleans its color.
- Clothes are woven too: `fabric.png` beside `paint.png` says where (red, green, blue), and the character's scene says as what (`red_fabric` and so on, `thread_size`, `weave`; 0 is plain color). `make.py fabric <name>` makes it from `art/characters/<name>/fabric.json` and stores the place on the cloth in metres in UV2 of `body.glb`, so anything that rewrites `body.glb` must run `fabric.py` afterward (`make.py` does). Leather, fleece and metal stay out of it.
- In shadow passes a character is nudged away from the light (`shadow_step`), so locks and folds do not speckle each other.
- `shaders/ink.gdshader` (and `ink_cut.gdshader` for see-through pictures) draws a character. The pencil lines are in `AO`, so they show in the shade and fade in the sun. ROUGHNESS 0.75 tells `finish.gdshader` to keep their fine lines, so do not use that value for anything else.
- Faces have their own shader, `ink_face.gdshader`. All built faces share one layout, so two pictures serve everyone: `art/face_form.png` (painted shade, flush, lines of lips, lids and nose, highlights) and `art/face_light.png` (how far a light can go around the head before each spot falls into shade). `tools/character_kit/face_maps.py` makes both; its taste settings are at the top. The face's own normals are a smooth ball on purpose: never use them to shape shadows. `InkCharacter._turn_light` tells the shader where the head points. `face_depth` and `dark_lashes` on a character's scene adjust one person. The mouth line is in `face_form.png`, not in `skin.png`.
- `tools/character_kit/face_paint.py` paints irises and eye whites. Run it only once on a finished character's pictures: the lid's shadow darkens again each time.
- `scripts/character_model.gd` joins a head to an outfit, paints them, and blends animations. It holds 80+ clips by name (for example `Sword_Regular_Combo`, `Idle_Lantern`, `Sitting_Idle`).
- All Quaternius packs share one 65-bone skeleton, so any outfit works with any clip. The importer drops `_Loop` from clip names.
- `tools/import_quaternius.gd` copies more pieces in from unpacked packs. Add them to its lists.
- If walk or run speed changes, rerun the smoke test: it checks for sliding feet.
- A character can have moves of its own: `own_walk`, `own_stand`, `own_run` and `own_walk_speed` on its scene. `Player` asks `CharacterModel.walk_speed`, and the steps keep up by themselves. The left foot must land at the start of a walk or run, as in the shared ones.
- A character can also have abilities of its own, set on its scene: `own_run_speed` with `own_sprint`, `speed_rush` (wider view and streaks at the edges, drawn by `rush` in `finish.gdshader`), and `own_jumps` (one chosen at random by `when`: run or stand), `own_jump_height`, `jump_push` and `momentum`. Everyone else keeps the shared values from `Player`. Example: Yuna, with her jumps as short lists in `art/characters/yuna/moves/jumps.py`.
- `habits` holds small things a character does now and then (`scripts/habits.gd`): one of many, at random, rarely, never the same twice in a row. The owner wants them varied and uncommon, or they get annoying. They play on top of the other moves, only on the bones they use, and stop for jumps and vehicles. Give each way of moving at least 3, or one keeps coming back.
- `art/characters/jericho/moves/` is the example: Blender scripts with taste settings at the top (`make_moves.py`) and the habits as short lists of where hands, head and feet go (`habits.py`). `tools/save_clip.gd` turns them into clips. The game's rest pose has the arms straight out, but Blender shows the pose the body was shaped in, so that tool measures from the latter.
- Prefer recordings of real people to moves made from formulas: the owner found the hand-made run blocky. `recordings/` there holds takes from the free Carnegie Mellon library (as BVH, from github.com/una-dinosauria/cmu-mocap; the index lists 2,500), `mocap.py` reads them, and `Recorded` in `make_moves.py` fits one to him, finds the stretch that loops and keeps his feet planted. To look at one first, set `MOCAP` to a folder of them and ask for the picture `try:102_10`.

- Bones named `hair_<lock>_1`, `_2` and so on swing by `scripts/hair_sway.gd` (`hair_pace`, `hair_stream` on the scene), not by Godot's spring bones: people move in 60 steps a second, and those springs feel each step and tremble on a fast monitor. A jacket or coat does the same when its scene sets `coat_pace` above 0 (Beatrice); other coats, scarves and `tails` still use the spring bones.

- `gear.glb` beside a character holds stiff things worn or carried, each mesh named `<bone>__<thing>`. Things in the hands show only through `hold(["spanner"])`.
- A character's mesh with the material `Metal` is drawn by `shaders/ink_metal.gdshader`: `metal.png` holds its color, and its alpha how shiny each spot is (`metal_shine` on the scene). The material `Glow` is a small lamp (`glow_color`, `glow_energy`).
- For armor, machines and layered clothes, build from separate pieces instead of sculpting one lump. `art/characters/yuna/build/` is the example: `shapes.py` has the helpers, `bake.py` joins and lays out the pieces, `paint.py` paints them and `rig.py` saves `body.glb`. Remove lining nobody can see, or it pokes through when an arm goes up. `art/characters/beatrice/build/` does the same for soft clothes, straight onto a finished skeleton with its face and hair kept: tables of outlines at the top of `shape.py`. Layers that lie on each other (collar and lapels) must share one set of weights (`w_drape`), worked out before hidden leather is removed. Bare skin below the neck has the material `BodySkin` and its picture `body.png`: never leave skin one flat color. Before rebuilding a part the owner has already approved, render the old and new shapes side by side and keep the old proportions. The recipe is "Rebuilding a body and clothes" in the `new-character` skill: settle shape and poses in Blender with `make.py poses <name>` (8 seconds), then `make.py outfit <name>` (1 minute) and one look and test at the end.
- `scripts/helper.gd` is somebody who works on a map: stations, a way between them, and a hello on E. Work is habits named for the station in `when`, played one after another through `busy_with`. Example: `_add_mechanic` in `undercity_buildings.gd`.

## Sound
- `SoundKit.play("steps/wood_walk", place, loud, pitch, vary, size)` plays any short sound. A folder in `sounds/` holds several versions of one thing; no version comes back until the others have had a turn, and each playing gets its own pitch and loudness. Never play one fixed file for something heard often: add a folder with at least 4 versions.
- `scripts/sound/soundscape.gd` makes everything around the player: wind, rain, birds, night, river, falls, fires and thunder. It asks `Atmosphere.heard_air`, `MapLand` and the river, and never names a map. Long sounds always play twice, out of step, with a drifting balance. Birds and drips are random moments of long recordings, one at a time, from random directions.
- What a place adds is in its `Surroundings`: `echo`, `insects`, `own_sounds` (names from `sounds/beds`) and `far_sounds` (folders). `GameMap.add_sound("fire", place, loud, reach)` marks a spot that sounds; only the nearest 6 are played. Torches and campfires do it by themselves.
- Roofs are found by looking up, so any building muffles the weather. `Soundscape.footing` says what feet touch: the map's ground, `own_footing`, `built_footing`, or the meta `footing` on a body.
- `scripts/sound/body_sounds.gd` is on every character: steps land with the feet of whatever animation plays, plus clothes, breath, voice and work. A character's scene sets `voice`, `voice_pitch`, `step_pitch` and `step_loudness`. Keep voices rare.
- `vehicles/motorcycle_sound.gd` blends four engine loops through five gears.
- `tools/sound_kit/make_sounds.py` makes all of `sounds/`: it copies out of the downloaded pack (`assets/Sounds`, not in Git or the game) and builds thunder, engine, creaks, sparks, steam, train and heartbeat from scratch. Its header has the command; loudness and choices are at the top. Volumes are kept in `user://sound.cfg`.

## Vehicles
- `vehicles/motorcycle/motorcycle.tscn` can stand on any map: add it as a child of the map, as `cinder_wells.gd` does. Riding feel is in its Inspector settings.
- Anything in the group `interactable` with `prompt_for(player)` and `interact(player)` answers the E key. `main.gd` reads the keys and passes wishes to `Player` (`drive_input`, `wants_brake`); vehicles read those, never the keyboard.
- While riding, the vehicle moves the player and `RiderPose` places hips, hands and feet on top of the animation, for any character on the shared skeleton. The skeleton shows that pose only inside `modification_processed`.
- `vehicles/tire_tracks.gd` presses tracks into soft ground and works on any map: it asks `MapLand` for the ground's height, color and materials. `shaders/dust.gdshader` draws all dust and flying sand; light passes through it, so it never turns dark against the sun.
- The bike leaves the ground when it falls away faster than gravity can follow (`holds` in `motorcycle.gd`). Do not glue it down again, or jumps stop working.
- To change the bike's shape, edit the scripts in `art/models/bike/`, then run `make_game.py` in Blender. Its header has the command.

## The DM screen
- `scripts/dm/dm_screen.gd` is the whole mode: G opens it, `main.gd` hands it the map, and the character waits meanwhile. It reads the DM's keys and mouse; `dm_camera.gd` only flies where it is told. `dm_panel.gd` is the list, `name_tags.gd` the names.
- Anything the DM puts down is a `Creature`: a body, a ring and a name around a `CreatureModel` (monsters), a `CharacterModel` (everyone in `characters/`) or a `Figurine` (stone stand-ins). One square is `Creature.SQUARE`, 1.5 m.
- A new monster is a folder in `creatures/` with a scene of the same name whose root is `creature_model.gd`, beside `body.glb` (facing +Z, with moves named `Stand` and `Walk`) and `paint.png` (alpha is shine). It then shows up in the list by itself. Set `walk_pace` to the speed its Walk was made for, or its feet slide.
- `art/models/thornmaw/` is the example: `build.py` (shape, skeleton and weights from one script), `moves.py` (tips planted on the ground, limbs pulled after them) and `finish.py` (paints and exports). Run them in Blender through MCP; they use a Blender scene of their own.
- Every change goes through `_remember` first, or undo misses it. Undo and saving share one table of `Creature.state()`: anything new about a creature, such as HP, belongs in there and in `_restore`.
- Barriers nobody can see belong in the group `unseen`, and a map's roof is called `Ceiling`, so the DM can point past them.
- When a game is started by a test, creatures are neither loaded nor saved (`remembers`).

## Commands (PowerShell, from this folder)
- Godot: `.\Godot\Godot_v4.8-stable_win64_console.exe` (not in Git)
- Import after adding files or classes: `<godot> --headless --path . --import`
- Smoke test: `<godot> --headless --path . --fixed-fps 60 --quit-after 40000 -s res://tests/smoke_test.gd` (exit code 0 = pass)
- The smoke test splits into parts that can run side by side: add `-- moving`, `-- characters`, `-- weather`, `-- maps`, `-- walls_a` or `-- walls_b`
- DM screen, as parts `table` and `maps` side by side: `<godot> --headless --path . --fixed-fps 60 --quit-after 20000 -s res://tests/dm_test.gd -- table`. Pictures (`test_output/small/dm.jpg`): `<godot> --path . --quit-after 6000 -s res://tests/dm_test.gd -- pictures`
- Weather pictures to `test_output/`: `<godot> --path . --quit-after 6000 -s res://tests/weather_pictures.gd` (add `-- w3 w5` for only some)
- Somebody at work on a map: `<godot> --headless --path . --fixed-fps 60 --quit-after 20000 -s res://tests/helper_test.gd -- undercity Beatrice`, and pictures of them (`test_output/small/helper_<name>.jpg`): `<godot> --path . -s res://tests/helper_pictures.gd -- undercity Beatrice engine:engine_pull:2`
- Riding test: `<godot> --headless --path . --fixed-fps 60 --quit-after 12000 -s res://tests/ride_test.gd` (without `--headless` and with `-- pictures`, it saves `test_output/small/ride.jpg`)
- Sound (needs real time, so no `--fixed-fps`): `<godot> --headless --path . -s res://tests/sound_test.gd -- steps`. The parts `steps`, `maps`, `things` and `mix` can run side by side. `-- mix save` keeps recordings in `test_output/sound/`
- Screenshots to `test_output/`: `<godot> --path . --quit-after 6000 -s res://tests/screenshots.gd` (add `-- 2 6` for only some)
- Character close-ups to `test_output/`: `<godot> --path . --quit-after 2000 -s res://tests/character_pictures.gd` (add a name such as `-- Ranger` to choose who)
- One sheet of a character's face, hand, front, back, walk and run (`test_output/small/character_<name>.jpg`): `<godot> --path . -s res://tests/character_sheet.gd -- Ranger`
- Faces with the sun on different sides, by day, sunset and night, on one sheet (`test_output/small/faces.jpg`): `<godot> --path . --quit-after 4000 -s res://tests/face_pictures.gd -- Yuna Beatrice` (add `flat` to compare with the unpainted face)
- How smoothly long hair swings (exit code 0 = smooth): `<godot> --headless --path . --fixed-fps 144 -s res://tests/sway_test.gd -- Beatrice` (run it at 60 too)
- River close-ups to `test_output/`: `<godot> --path . --quit-after 6000 -s res://tests/river_pictures.gd` (add `-- r1 r4` for only some)
- Night glow from near, middle and far, and the moon, on one sheet (`test_output/small/glow.jpg`): `<godot> --path . --quit-after 6000 -s res://tests/glow_pictures.gd`
- Grass and flowers underfoot, on one sheet (`test_output/small/grass.jpg`): `<godot> --path . --quit-after 6000 -s res://tests/grass_pictures.gd`
- Undergrowth on one sheet (`test_output/small/undergrowth.jpg`): `<godot> --path . --quit-after 6000 -s res://tests/undergrowth_pictures.gd`
- Wood, planks, metal, cloth and bone on one sheet (`test_output/small/materials_in_game.jpg`): `<godot> --path . --quit-after 2500 -s res://tests/material_pictures.gd`
- All six fabrics on the moor and the clothes of characters up close (`test_output/small/fabrics_in_game.jpg`): `<godot> --path . -s res://tests/fabric_pictures.gd -- Beatrice Yuna Jericho`
- The water's edge by day, at night and in snow on one sheet (`test_output/small/shore.jpg`): `<godot> --path . --quit-after 3000 -s res://tests/shore_pictures.gd`
- Walls near and at a slant (`test_output/small/walls_<map>.jpg`; maps can run side by side): `<godot> --path . --quit-after 90000 -s res://tests/wall_pictures.gd -- granvale`, `-- timber` for beams, cut ends and frames up close, or `-- speed` for their speed (run alone, about a minute)
- Windows in every state on one sheet (`test_output/small/windows.jpg`): `<godot> --path . --quit-after 6000 -s res://tests/window_pictures.gd`
- Prove a map did not change: `<godot> --path . -s res://tests/map_compare.gd -- save valley` before the work, `-- check valley` after
- Check that maps work, all or by name: `<godot> --headless --path . --fixed-fps 60 -s res://tests/map_check.gd -- moor`
- One sheet of pictures of a map (`test_output/small/map_<name>.jpg`): `<godot> --path . --quit-after 9000 -s res://tests/map_pictures.gd -- moor 1`
- Buildings inside and out, on one sheet (`test_output/small/buildings.jpg`): `<godot> --path . --quit-after 6000 -s res://tests/building_pictures.gd` (add `-- undercity`, and numbers for only some views)
- Check that the light stays steady as the camera turns, after changing the sun or shadows: `<godot> --path . -s res://tests/turning.gd -- sunken_grove moor` (exit code 0 = steady; add 0, 1 or 2 for a quality)
- What each effect costs, by switching them off in turn (run alone): `<godot> --path . -s res://tests/cost.gd -- quality=2` (its top lines list more options)
- On the RX 5700 XT computer, add `--rendering-driver d3d12` before `-s` in every command that opens a window
- Speed at each quality (run alone): `<godot> --path . --quit-after 20000 -s res://tests/speed.gd` (add `-- river` for only the river, `-- map cave moor` for other maps)

## Saving context (the owner asked for this)
- Build one roadmap item at a time, not a whole group, then stop for the owner to test. Suggest a new chat for the next item.
- Check pictures using the small copies in `test_output/small/`. Open a full-size picture only when a detail cannot be judged from the small one.
- The owner opens the game to judge looks. Do not take pictures unless one is needed to catch something broken, and look at each one as few times as possible.
- Search first, then read only the files or line ranges needed. Do not print whole folders of code.
- Keep command output short: show failures and results, not full logs.
- Test once, at the end: the smoke test parts and `map_check` side by side (about 15 seconds). If something fails, fix it and rerun only that part. Run the speed, turning, map comparison or picture scripts only when the change could plainly break what they measure, once each. Do not test the tests or chase side questions: the owner checks the game anyway.
- Do not send pictures at the end; say where to walk in the game to see the change.

## Conventions
- Godot 4.8 standard, GDScript with static typing, text file formats only.
- 1 unit = 1 metre. Characters face -Z.
- Matters of taste are `@export` settings with a `##` description, so they show in the Inspector.
- Maps live in `maps/<name>/`; each has a `SpawnPoint` marker.
- Players express intent (`move_direction`, `wants_run`, `request_jump()`) and `Player` acts on it. Keep keyboard reading out of `Player`, so the network can drive it in milestone 2.
- Input actions are defined in `scripts/game_input.gd`.
- Record every outside asset in `ASSETS.md`.
- Commit after each working step with a plain-English message.
- Pushing is not a release: add a version to `CHANGELOG.md`, or a version tag, only when the owner says so.
