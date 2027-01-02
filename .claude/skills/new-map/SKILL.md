---
name: new-map
description: Make, change or fix a map for 3D Tabletop from a plain description, such as "a misty island with a ruined tower" or "a crystal cave". Use whenever someone asks for a new place, map, level, scene, dungeon, cave or landscape in this project, or wants one adjusted.
---

# Make a map

A map is one folder, `maps/<name>/`, built from the shared kit in `scripts/map_kit/`. Change only files in that folder. The game finds the map by itself: no list to edit.

`<godot>` below is `.\Godot\Godot_v4.8-stable_win64_console.exe` on Windows. Otherwise use Godot 4.8 wherever it is installed. If it is missing, see `README.md`. In a fresh copy of the project, run `<godot> --headless --path . --import` once first.

## Steps

1. **Find the story first.** Write it at the top of `<name>.gd`, in five short answers. Without it, houses end up in a row, because nothing says why they are where they are.
   - **Why is this place here?** A bridge, a spring, a mine, a harbor, a shrine. It goes at the heart, and the roads lead to it.
   - **Who holds power, and who does not?** Power takes the best spot: high, on the square, in view. The poor squeeze in where land is left.
   - **What went wrong?** One event with a date: a fire, a flood, a debt. It changes at least three places.
   - **What was everybody just doing?** Three to five small scenes that show it without a word of text (`MapScenes`).
   - **What does each building do for the story?** One line each. A building without a line does not get built.
   The best sight should also be the story's: the burned hall above the square, not just a tall tower.
2. **Choose how people build.** Never assume wood and shingles. Set `building_style` in `<name>.tscn` to a file from `styles/`: `steam_slum` (sooty brick tenements, pipes, tanks, stacks), `brass_quarter` (well-off steampunk: turrets, slate mansards, green copper), `clean_future` (white curved floors, glass, spires) or `old_fantasy` (thatch, shakes, tiles, plaster and beams). The first three are towns of whole models with paved streets and a city on the horizon. The setting of the owner's campaign is steampunk and futuristic first, with fantasy beside it. If the description fits none, copy the closest file and change it. See "Styles" below.
3. **Picture it.** From the description decide: open sky or underground, what ends the play area (walls or a drop), water or not, the colors, 5 to 12 lights, and the one sight people will remember. Fill gaps with good taste instead of asking many questions.
4. **Copy the closest example:** `<godot> --headless --path . -s res://tools/new_map.gd -- <name>` (open sky, with the current look switched on), or add `from tarnholm` or the name of any other map in `maps/`. For a place underground, start from the plain one and follow "Caves" below. For a village, start from the plain one too and read how `tarnholm_land.gd` uses `Settlement`. Names look like `frozen_lake`.
5. **Shape the land** in `<name>_land.gd`, with its settlement if people live there. **Look at the plan before building any detail:** `<godot> --headless --path . -s res://tests/layout_plan.gd -- <name>` takes 3 seconds, saves `test_output/small/plan_<name>.png` and says in `LOOK` lines what is dull about the layout: houses in rows, equal gaps, all facing one way, all plain boxes. Fix those in the wishes, not by moving single houses. Then lights and landmarks in `<name>.gd`, then colors in `<name>_colors.tres`, then plant counts, `surroundings` and `SpawnPoint` in `<name>.tscn`.
6. `<godot> --headless --path . --import` and fix any errors.
7. **Check it:** `<godot> --headless --path . --fixed-fps 60 -s res://tests/map_check.gd -- <name>`. Each failure says how to fix it. Repeat until all pass. `LOOK` lines are advice about the layout.
8. **Look at it:** `<godot> --path . --quit-after 9000 -s res://tests/map_pictures.gd -- <name> 1`, then open `test_output/small/map_<name>.jpg`. The first picture is the plan from above, north up. Moods: 0 golden hour, 1 morning, 2 night, 3 dread. To look from chosen places: `-- <name> 1 at 12,-4,90 -20,3,180` (x, z, turn in degrees; 0 looks north, 90 looks west).
9. Improve what looks dull or wrong, then repeat 7 and 8. One or two rounds is usually enough.
10. Tell the person: open the project in Godot, press F5, press Tab, and click the map's name. Say where to walk.

## Rules of the world

- 1 unit is 1 metre. North is -Z, east is +X. The middle of the map is (0, 0), and it must be inside the play area.
- Play areas are modest, 50 to 120 metres across (up to about 600: set `grid = 2` in the land and the ground is built in pieces, see `WideGround` and `maps/granvale`). Vastness comes from far land, haze and sky.
- A character is 1.8 m tall, jumps 1.3 m and walks 2 m/s. Slopes over 45 degrees stop them.

## The land: `<name>_land.gd` extends `MapLand`

Everything asks these functions, so they must agree with each other.

| Function | Meaning |
|---|---|
| `height_at(x, z)` | Ground height. Keep play areas near 0. Add river, walls and drop in that order, and end with `return settle(level, x, z)`, which joins it to the land far away |
| `edge_distance(x, z)` | 0 in the middle, 1 at the edge. People must be stopped before 0.94 where a wall ends the map |
| `wall_at(x, z)` | 0 at a wall's foot, 1 on top. Start it near `edge_distance` 0.9 and rise 12 m or more within 4 to 8 metres |
| `from_drop(x, z)` | Metres inward from a cliff that falls away, negative beyond it. Leave out if there is none |
| `ceiling_at(x, z)` | A cave's roof. Leave out for open sky |
| `blocks_view(x, z)` | True where trees would hide a view you want kept |

Rock faces, ivy and the safety fence are laid along these edges automatically. A map can have walls, a drop, or both.

Set in `_init`, after `super(map_seed)`:
- `size_x`, `size_z`: whole, even metres. Must reach past the walls or the foot of the drop (about 12 m beyond the edge).
- `wall_height`, `lake_level` (far lakes; leave out for none), `far_radius` (0 for caves).
- `set_play_area(Rect2(...))`: where trees, rocks and plants are tried.

Tools: `_noise.get_noise_2d(x, z)` gives gentle bumps, about -0.5 to 0.5, tens of metres wide. `_broad` gives hills. `smooth_min(a, b, melt)` joins shapes: take each room's distance divided by its radius and join them, as under "Caves".

### Caves
Two chambers and a passage, each a distance divided by its radius, melted together. In the land:

```gdscript
func edge_distance(x: float, z: float) -> float:
	var spot := Vector2(x, z)
	var passage := spot.distance_to(Geometry2D.get_closest_point_to_segment(spot, SOUTH, NORTH)) / 7.5
	var chambers := smooth_min(spot.distance_to(SOUTH) / 17.0, spot.distance_to(NORTH) / 21.0, 0.3)
	return smooth_min(chambers, passage, 0.3) + _noise.get_noise_2d(x * 1.6, z * 1.6 + 500.0) * 0.16

func wall_at(x: float, z: float) -> float:
	return smoothstep(0.9, 1.16, edge_distance(x, z))

func height_at(x: float, z: float) -> float:
	return _noise.get_noise_2d(x * 1.4, z * 1.4) * 1.6 + wall_at(x, z) * wall_height

func ceiling_at(x: float, z: float) -> float:  # dips behind the top of the walls, or there are holes
	return lerpf(10.0 + _noise.get_noise_2d(x * 2.5, z * 2.5) * 2.0, 5.0, smoothstep(0.85, 1.2, edge_distance(x, z)))
```

In `_init`: `far_radius = 0.0`, `wall_height = 14.0`. Remove `from_drop`, `blocks_form`, the stream (unless it runs under the rock) and everything else of the open moor. In the scene: `surroundings` is `underground.tres`, `ground_surface = 2`, `tree_count`, `far_tree_count`, `bush_count`, `wildflower_count`, `log_count` and `lushness` are 0, and `far_land`, `calm_meadow`, `graphic_trees`, `open_country` and `broken_rock` are left out. Ferns and mushrooms do well. Light it with torches, crystals and a `SHAFT`.

### Rivers
The older kind, one per map, always flowing from south (high z) to north. Extend `RiverCourse` and override `center(z)`. Set `starts`, `ends`, `banks_end`. Give it a spring (`is_spring`, `pool`, `pool_radius`), or a waterfall (`has_source_fall`, `fall_foot`, `brook_from`, as in `valley_terrain.gd`). Set `has_end_fall` if it leaves over a drop. Pass the ground through `river.carve` before adding walls. No river: leave `river` unset.

### Streams (any direction, several, into lakes)
Use these instead of a `RiverCourse` when water should wind down from hills, join other water or reach a lake. In the land's `_init`, after the lake and the paths and before a settlement: `add_stream(_shape_at, Vector2(from), Vector2(to), 5.0, around)`. It finds its own way down and digs its own valley. `around` is a `PackedVector3Array` of circles (x, z, radius) to stay out of. Add the main stream first, then those that should join it: aim them at a spot on it. In `_shape_at`, end with `return settle(cut_streams(level, x, z), x, z)`, with `lake.carve` inside if there is a lake. Falls, rapids, stones, springs, sound, fish and bridges where a `wear_path` crosses come by themselves. `stream_stones`, `river_murk` and `river_ripples` adjust them. Draw the plan with `tests/layout_plan.gd` and move the start if the way does not suit the story. Example: `maps/tarnholm`.

### Lakes
One per map. Copy `maps/tarnholm`: its `Tarn extends LakeShape` answers `shore_at(x, z)`, metres from the shoreline, negative on water. Set `level`, call `measure(reach)` once and put it in `lake`; `height_at` passes the ground through it as `tarnholm_land.gd` does. The land needs `grid = 2`. People swim and boats float by themselves. In the scene, set `reed_count`, `lily_count` and `gull_count`.

- Boats: add `res://vehicles/boats/rowboat.tscn` or `sailboat.tscn` to the map on the water (`_moor` or its like in `tarnholm.gd`).
- Piers: `MapPier.lay(self, from, to, wide, top, rails)`. Houses in boards or on posts: `HarborHouse`. A lighthouse: `Lighthouse`.
- Nets, barrels, crates, fish racks and more: `PropKit.names("harbor")` lists them, `PropKit.stand` places them.
- Paths: `terrain.wear_path(points, wide)`.
- A pond or flooded pit instead of a lake: set `is_pond = true` on the `LakeShape`, as `maps/granvale` does.
- Check it with `tests/boat_test.gd` and look with `tests/lake_pictures.gd`.

## Lights and landmarks: `<name>.gd` extends `GameMap`

In `_build_landmarks()`:

```gdscript
add_light(MapLights.Kind.CAMPFIRE, Vector2(9.0, 15.0))                      # x, z
add_light(MapLights.Kind.LANTERN, Vector2(-1.5, 15.0), 140.0)                # turned, in degrees
add_light(MapLights.Kind.CRYSTAL, Vector2(7.0, -29.0), 0.0, Color("a070ff"))
```

Kinds: `TORCH`, `CAMPFIRE`, `LANTERN`, `CRYSTAL`, and `SHAFT` (daylight through a cave roof). Mix warm and cool, leave darkness between them, and use them to lead the eye. Never make your own `OmniLight3D`: the kit limits shadows for speed.

For stonework use `PaintKit`: `add_block`, `broken_column`, `arc`, `faceted`, `add_mesh`, `add_shape`, with looks from `PaintKit.paint(colors.stone_color, PaintKit.Surface.STONE)` or `PaintKit.glowing(...)`. `maps/valley/valley_ruins.gd` shows a stone circle, an arch and a tower. Place things with `terrain.ground(Vector2(x, z))`, and call `terrain.keep_clear(place, trees, plants)` around them, and `terrain.keep_bare(place, radius)` to keep grass off.

Always say what a thing is made of, or it looks flat: `ROCK`, `STONE` (worked and worn), `EARTH`, `TURF`, `PEBBLES`, `BARK` (trees and rough logs), `WOOD` (beams, posts, single boards), `PLANKS` (floors, walls, crates, doors), `CLOTH`, `BONE`, or metal through `PaintKit.metal(color, rust)`, where rust runs from 0 to 1.

Walls and stone floors have their own: `PLASTER`, `CLAY`, `BLOCKS` (cut stone in rows), `FIELDSTONE` (rough stones), `BRICK`, `FLAGSTONES`. Give them `PaintKit.Grain.Y` as the third argument on anything turned at an angle. Old walls: `PaintKit.old_plaster(color, 0.3)` has holes with brick behind them; never lay bricks on top of plaster.

Cloth is woven: `PaintKit.fabric(color, PaintKit.Fabric.CANVAS)` for tents, sails and awnings, `WOOL` for blankets and rugs, `LINEN` for sheets and sacks, `SATIN` for banners and fine curtains, also `TWILL` and `KNIT`. Give folds real shape in the mesh; the material brings only threads and their shine.

Wood has a grain. Make beams, posts and single boards with `Timber.mesh(size)` instead of a box or `add_block`: they get cracks, rings on their cut ends and worn corners, and the grain follows their length by itself. Round poles are `Timber.pole(top, bottom, height)`. Give each thing its own wood with `Timber.kind(color, Timber.number_at(place))`, so that a map is not all one brown. For anything that leans, turns or lies down, say which way its length runs: `PaintKit.paint(color, PaintKit.Surface.WOOD, PaintKit.Grain.X)`. `X`, `Y` and `Z` are the thing's own directions, and the pattern then turns with it. The camp in `tools/map_template/map_template.gd` uses wood, planks, cloth and metal.

The ground mixes materials by itself: bare earth wherever `keep_bare` is used, melting into the grass, damp soil along the river (or whatever `bank_surface` says, such as `PEBBLES` for a mountain stream), rock where it is steep. To add a path or a muddy spot, override `ground_mix(x, z, upness)` in the land and return earth, river bank and rock, each from 0 to 1. For a desert, set `sandy_ground` (wind ripples and cracked clay, wherever the land's `loose_at` and `clay_at` say so), `blowing_dust` and `far_land = "badlands"`, as `maps/granvale` does.

Banks, stones and anything else made with `PaintKit` get wet beside the river by themselves, and the water laps against them. Build things right into the water's edge: piers, steps and walls will look soaked at the foot.

### Villages and towns
Never write a list of house positions. Describe the place and let `Settlement` find the spots. `maps/tarnholm` and the Shelves in `maps/granvale` are examples.

In the land's `_init`, after the river or lake:

```gdscript
var town := Settlement.new(self, SQUARE, map_seed)      # the heart: why the place is here
town.sight = SQUARE                                      # what a house with the wish `view` looks at
town.keep_open(SQUARE, 6.5)
town.keep_view(SQUARE, HALL, 3.4)                        # nobody builds in this line of sight
town.add_lane("Toll road", Vector2(-46, 2), SQUARE, 3.0) # bends with the slope by itself and crosses water where it is short
town.set_down("Hall", "Burned two winters ago", HALL, -70.0, Vector2(13, 9))   # only for the one or two places the story fixes
town.want("Reeve", "Kept the toll, and now keeps it for himself", Vector2(12, 8.6), {"heart": 1.6, "view": 1.0})
town.want("Clerk", "Counts the reeve's money", Vector2(5.4, 7.6), {"beside": "Reeve"})
town.grow()
settlement = town
```

- Wishes run from -1 (avoids it) to about 1.6 (wants it badly): `heart`, `water`, `high`, `view`, `crowd` (close to others), `lane`. `beside` builds wall to wall with somebody, `on` names a lane. `wealth` (0 to 1; without it, whoever is named first is richest) and `purpose` (`"shop"`, `"inn"`, `"works"`, `"store"`, `"hall"`, else a home) decide what the house looks like in the style of the place. Ask in order of power: whoever comes first gets the better spot.
- Pass the ground through `settlement.shape(level, x, z)` in `height_at`, as `tarnholm_land.gd` does, so houses stand on level ground.
- In `_build_landmarks()`, `buildings.settle(town.plot("Reeve"))` builds on a plot, in the style of the place: right place, right size, joined to its neighbor. Plots also give `out(place)` (from the plot's own metres to the map), `turn` and `yard`.
- The hill is shaped for the village by itself: lanes climb evenly, the square is a terrace, houses are cut into the slope with a wall behind them. Pass the ground through `settlement.shape(level, x, z)` in `height_at`, and do not flatten places for houses by hand. A slope of 10 to 25 percent gives the best villages.
- `MapLinks.join_up(self, town)` lays every bridge, flight of steps and terrace wall the lanes need. Call it after the houses. Also `enclose(self, plot, kind)` for a yard (a map with a style picks the fence by itself; otherwise `Fence.RAILS`, `PALES`, `WATTLE`, `SHEETS`, `RAILING`; -1 is always field stones), `stone_wall`, `retaining_wall`, `fence`, `steps`, `bridge`, `garden` and `washing_line`. A place whose pieces touch looks lived in; one with loose houses on grass does not.

### Styles
A `BuildStyle` in `styles/` says how people build: walls, cladding, roofs, frames, doors, chimneys, gutters, pipes, hoods, lamps, signs, what stands on roofs and hangs on walls, rust, patches, fences and far towns. Lists called ladders run from the poorest house to the richest.
- **Styles with a `town`** (the first three) use whole buildings from `props/towns` instead of the building kit. Write the map the same way: `Settlement`, `buildings.settle`, `MapLinks.join_up`. Say `"purpose"` and `wealth` in every wish, because they choose the model, and the plot takes its size. Each house brings its walls, roof, windows, ground floor and furniture, so `add_story`, `add_stairs`, `add_wing`, `add_table` and the like do nothing there, and only ground floors can be entered. `join_up` also lays curbs, lamps and street furniture. `MapStreets.centerpiece(self, spot)` puts something fitting in the middle of a square. Old-world scenes, garden beds and lanterns are replaced by things of that street; `QUARREL`, `GRAVES`, `VIGIL`, `MENDING_NETS` and `BOAT_REPAIR` stay.
- Leave room: these houses are 6 to 13 m wide, works up to 19 m. Whoever finds no room takes a smaller model.
- The city appears by itself about 2 km away, on level land that can be seen, unless `far_towns` and `far_castles` are both 0. Keep `open_country` near 0.8, so the land before it is not empty.
- A new model is a function in `art/models/town/steam.py`, `brass.py` or `future.py` (names begin with `small_`, `home_`, `shop_`, `large_` or `works_`); `forms.py` has the larger shapes. A new family is a new file there, its pieces in `street.py` and `cities.py`, its lists in `map_streets.gd`, and a style that names it.
- `buildings.add_quarter(middle, reach, load("res://styles/brass_quarter.tres"))`, before the houses, gives part of a map another style.
- On a single house, set `wealth`, `purpose`, `wear` and any color by hand; a color set by hand wins. Set `wealth` and `purpose` before `add` (on a `MapBuilding.new()` passed as `made`) if they should also decide the walls.
- The rest follows from the place: more rust near water and on poor or worn houses, steeper roofs where windows freeze, faded walls on sand, machines away from the lane, awnings on shops. Nothing covers a window, a door or a neighbor.
- To try a map in another style without changing it, `map_check` and `building_pictures` take `<name>:steam_slum`.
- New pieces are modeled, never put together from boxes in code: add a function to `art/models/parts/build.py` (its header has the command, 5 seconds), import, and name it in a style. Things on walls and roofs also need a line in `WALL_THINGS` or `ROOF_THINGS` in `house_parts.gd`.

### Small scenes
`MapScenes.play(self, MapScenes.Scene.GRAVES, Vector2(12, 4), 90.0)` outdoors, `MapScenes.indoors(house, MapScenes.Scene.SUPPER, 0, Vector2(-0.6, -0.8))` on a floor, `MapScenes.beside(self, MapScenes.Scene.FORGE, house.spot_beside(MapBuilding.Wall.RIGHT, 0.6, 1.2))` under a lean-to. The list with sizes is at the top of `map_scenes.gd`. Pick only those the story asks for, three to eight on a map, and put them where people pass. Many have somebody at work in them; for one person alone use `Bystander`, and for a real character who greets people, `Helper`.

### Buildings people can enter
Use the kit for these. It makes floors, stairs, railings, beams, roofs, doors that open with E, true windows, a foundation and steps to the ground, and keeps rain and snow out. `maps/tarnholm/tarnholm.gd` has an inn with two floors, many small houses and a lighthouse with five to copy.

```gdscript
var inn := buildings.add("Inn", Vector2(0.0, -8.0), 0.0, Vector2(13.0, 9.0), MapBuilding.Style.TIMBER)  # middle, turn (0 faces south, 90 east), width and depth
inn.add_story([MapBuilding.door(MapBuilding.Wall.FRONT), MapBuilding.window(MapBuilding.Wall.LEFT, 1.5)])  # ground floor; metres from the wall's middle, to the right as seen from outside
inn.add_story([MapBuilding.window(MapBuilding.Wall.FRONT, -3.0)])                                          # the next floor up, as many as you like
inn.add_stairs(0, Vector2(-5.3, -3.6), Vector2.RIGHT)                                                      # from floor 0 up to 1
inn.add_inner_wall(1, Vector2(-6.4, -1.0), Vector2(6.4, -1.0), [MapBuilding.door(MapBuilding.Wall.FRONT)]) # rooms
inn.add_lamp(0, Vector2(0.0, 1.0))
```

- Kinds: leave the last argument out (`LOCAL`) and the style of the place decides. Or wish for `TIMBER` (plaster and beams over stone), `STONE`, `WOOD`, `ADOBE` or `IRON`; the style may still build that its own way (`instead`). Set `wall_color`, `roof_color`, `wear` and the other colors on the building. `roof` is `GABLE` (an attic) or `FLAT` (a terrace); stairs from the top story lead up to either. `masonry` is what stone parts are built of (`PaintKit.Surface.FIELDSTONE`, `BLOCKS` or `BRICK`), `chimney` and `chimney_color` do the same for chimneys, and `crumble` (0 to 0.6) lets plaster fall off a `TIMBER` house, baring brick. Plaster chips and gathers dirt around beams, windows and corners by itself; `wear` (0 to 1.3, normally 1) says how much.
- Plans are metres from the middle of the building: x to the right, y toward the front.
- A story is 3.2 m tall unless you say so. Its stairs run 1.35 m forward for each metre up (4.3 m), and need 0.8 m free before and after. Put the next flight along another part of the wall. Attic stairs must arrive under the ridge, where there is headroom.
- Not every house is a box. Mix these, each for a reason:
  - `add_wing(side, at, plan)` returns a second part standing out from a wall, open to the house. Give the house its ground story first, then add stories to the wing. Equally tall, their roofs grow together.
  - `add_lean_to(side, at, wide, deep, closed)`: a shed for a forge, firewood or a cow. It answers false where the hill would bury it, so put its scene behind an `if`.
  - `add_landing(level, side, at)`: a boarded way from an upper door to the hill behind, so a house has a street on two levels. Ask `town.hill_behind(plot)` first; it needs more than about 2.6 m.
  - `ArchHouse.over(self, title, lane, share, size)`: a gateway over a lane, with rooms above if it has a second story.
  - `RuinHouse.new(0.5, true)` as the last argument of `settle` or `add`: the same building, broken down (0 to 1) and burned.
- Also: `gap` (a doorway without a door), `add_balcony` (give that story a door in the same place), `add_chimney`, `add_table`, `add_bed`, `add_shelves`, and `spot_on(level, place)` for your own things.
- Lamps count toward the 40 lights a map may have. Choose fairly level ground: the foundation evens out the rest.
- `map_check` walks through every door and up every staircase. `tests/building_pictures.gd` shows how to take pictures indoors.

### Windows
The building kit places its own. Any other building needs windows from the kit, never a plain glowing or dark box. Call these in `_build_landmarks()`:

```gdscript
var place := Transform3D(Basis(Vector3.UP, deg_to_rad(90.0)), Vector3(4.02, 1.7, -8.0))  # turned to face out, 2 cm in front of the wall
windows.add_window(place, Vector2(1.1, 1.3))                                            # nobody can go in: a painted room behind glass
windows.add_window(place, Vector2(1.1, 1.3), MapWindows.Room.EMPTY, 3.0)                # an abandoned house, 3 times as worn as the rest
windows.add_clear_window(place, Vector2(1.1, 1.3), 0.4)                                 # people can go in: true glass
```

Rooms: `HOME`, `STORE`, `WORKSHOP`, `EMPTY`, `ANY`. Frames and sills are included. True glass needs a real hole in the wall, with an unseen block across it so nobody climbs through. `MapBuilding` does this for you.

Then make the glass suit the place, in `<name>.tscn`. Snow, frost and raindrops from the weather come by themselves.

| Place | `window_dust` | `broken_windows` | `boarded_windows` | `window_frost` | `window_moss` | `lit_windows` |
|---|---|---|---|---|---|---|
| Lively town | 0.15 | 0 | 0 | 0 | 0 | 0.7 |
| Slum, mine or factory | 0.65 | 0.3 | 0.15 | 0 | 0 | 0.45 |
| Abandoned or haunted | 0.8 | 0.6 | 0.3 | 0 | 0.3 | 0.05 |
| Frozen north | 0.15 | 0.05 | 0.05 | 0.7 | 0 | 0.6 |
| Swamp or deep forest | 0.4 | 0.15 | 0.1 | 0 | 0.6 | 0.4 |
| Desert | 0.75 | 0.1 | 0.1 | 0 | 0 | 0.4 |

## Settings: `<name>.tscn`

- `ground_surface`: what open ground is made of. Leave out for turf. Use 2 (earth) for caves and towns, 0 for bare rock, 4 for pebbles. `earth_color` in the colors file tints the bare patches.

- `surroundings`: leave out for open sky, or use `res://surroundings/sheltered.tres` (deep woods, roofed ruins) or `underground.tres`. Copy one into the map's folder to change its values. Its Color group (`grade_shadows`, `grade_middle`, `grade_lights`, `saturation`) tints the whole place in every mood; middle gray changes nothing.
- Sound comes by itself: weather, birds, night, river, falls, fires and footsteps follow the map. To give a place its own voice, set the Sound group of its `surroundings`: `echo` (0 open, 0.3 a street, 0.8 a cave), `insects`, `own_sounds = Dictionary[String, float]({"eerie": 0.4})` with names from `sounds/beds`, and `far_sounds = Array[String](["work/creak"])`. In `_build_landmarks`, `add_sound("current", place, 0.4, 8.0)` makes one spot hum. `own_footing` and `built_footing` on the map say what the ground and its buildings sound like (`mud`, `metal`, `tile`, any name in `sounds/steps`).
- Rock: `broken_rock = true` gives every cliff, wall and boulder real, broken rock. `rock_kind`: leave out for jointed mountain rock, 1 for level layers as in a desert canyon. `rock_dip` tilts the layers, `damp_rock` (0 to 1) runs dark streaks down it, `rubble` is how many stones lie below.
- Ledges: `ledge_height` (about 4 to 6, 0 for none) lets hard rock break out of the hills by itself, along the hillside, wherever they are steep enough; `ledge_share` is how much of that rock shows. Gentle land gets none: raise the hills if you want some. They come before your landmarks, so say in `blocks_form(x, z)` of the land where buildings and other landmarks will stand. `height_at` must end with `break_out(settle(level, x, z), x, z)`, or none appear. To put a rocky bench with a way up in a chosen place, override `_leave_benches(ledges)` in the map: `ledges.add_bench(Vector2(20, -10), 11.0, 4.2, Vector2(38, -6), 4.6)` (middle, radius, height, foot of the way up, how wide the way is). `map_check` walks the ways up.
- Sky, in the `surroundings`: `cloud_flocks`, `cloud_towers`, `cloud_streaks` (0 to 1 each) and `smog` with `smog_color` for cities. Color: `pure_color` and `quiet_land` are on in `meadow.tres`; keep them on. The Color plan in the colors file (`plan` about 0.6, `plan_main`, `plan_accent`, `plan_rock`) pulls the whole map toward one main color, one accent and one rock color: choose them on purpose.
- `ground_wear` (0 to 1.5, off by default) ages the place where buildings stand: soil against walls, damp and moss in closed corners, dirt on the foot of walls, small stones around rocks. 1 is a lived-in village. It needs `contact_shadows` in the map's `Surroundings`, as `surroundings/meadow.tres` has. `add_stain(spot, reach, strength)` in `_build_landmarks` leaves oil or soot.
- `edge_wear` (0 to 1.5, 1 in the template) chips and cracks the edges of every house by itself: metal, brick, stone and concrete in the styles `steam_slum`, `brass_quarter` and `clean_future`, and stone and brick on all other houses, whose wood and plaster wear anyway.
- `thickets` (0 to 1, 0.85 in the template) gathers bushes, ferns and flowers into thickets with a reason: at the edge of trees, by rocks, cliffs and water, and as brambles along fences nobody tends. The rest stand alone. `bush_count`, `fern_count` and `wildflower_count` still say how many there are.
- `near_glow` (0 to 2, 1 in the template) lets lit windows, signs and furnaces color the ground and walls near them at night. Lamps, fires and windows do it by themselves. For anything else that glows, call `add_glow(place, color, reach, power)` in `_build_landmarks`.
- `map_seed` rearranges everything. For the simple, graphic nature of the valley, set `graphic_trees`, `graphic_plants` and `calm_meadow` to true and `painted_fields` to 1 (grass painted on far ground), and give the map a `Surroundings` with the light settings of `surroundings/meadow.tres` (`mist_level` is the height of the ground). `calm_meadow = true` gives graphic grass in three greens that flow along the wind, as in the valley; `grass_type` then does nothing. Its clumps, waves of wind and shine are in the group Calm meadow, and `rolling_wind = true` lets flowers and bushes bend to the same gusts. `grass_type`: leave out for a mixed meadow, 1 for a short lawn, 2 for wild and tall, 3 for dry and wiry. `lushness`: how thick the grass is, 0 for none, 0.4 for sparse, 1 for a full meadow. The size of the map does not matter.
- Counts for trees, rocks, bushes, ferns, flowers, mushrooms, logs and stalactites. Zero is fine.
- The best far scenery is a grown landscape: `far_land = "alps"` (high mountains, lakes, forests) or `"highland"` (gentle hills) or `"lakeland"` (a long lake among high mountains), with `far_tree_count = 0`. Turn it with `far_land_turn` until the view is good. For a land of its own, run `tools/far_land/make_land.py` (its header explains how) with any number, such as `alps=23`, and use `alps_23`.
- Simpler far scenery, on maps with land beyond them and no `far_land`: `far_woods` (0 to 2), `far_towns`, `far_castles`, `far_peaks` (0 to 2). They cost very little, so leave them on unless the place should feel empty. Towns go where players can see them. Leave an open side in the map, or nobody will see any of it.
- `cliff_ruggedness`, `moss_amount`, `hanging_plants`, `river_murk`, `river_ripples`.

## Making it beautiful

- Give the map its own palette. Two related ground colors and one accent beat many colors.
- Put the start so the first view, looking north, shows the best sight.
- Neighboring things should differ in material, not only in color.
- Vary height, and hide part of the map behind a bend or a rise.
- Judge it in the mood it is meant for, and in one other.

## Not possible yet

Lakes on maps with `grid = 1`, round buildings from the building kit, wings over water, and caves with several levels of ground. Say so, and offer the nearest thing that works. Do not change `scripts/map_kit/` for one map. If the kit truly needs something new, tell the person first, and prove old maps are unchanged with `tests/map_compare.gd`.
