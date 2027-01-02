# Speed work

Newest first. Part two is from 1 January 2027, part one from 27 December 2026.

# Part two: 1 January 2027

The goal: look at everything the game draws, not at one thing, and make it cheaper without changing how it looks.

## Where the time went

`tests/census.gd` counts triangles and times every group of things by switching it off. In the valley at its starting point, before this work:

- A whole frame drew 4.7 million triangles on Low and 6.8 million on High. Everything is drawn twice (once for depth and outlines, once for color), and what casts shadows up to four times more.
- **Trees are cheap.** About 4,000 to 5,400 triangles up close, a simpler crown beyond 42 m, plain balls for the shadow. All 45 trees together cost 0.5 ms on Low.
- **Bushes:** 900 to 3,200 triangles each, drawn in patches of 28 m. **Grass:** 60 a tuft up close, 12 beyond 10 m; about 83,000 tufts, 1.2 million triangles on High.
- **The surprises:** stones of 896 triangles each, mostly the size of a fist; far mountains that worked out their shade anew for every corner in every frame; the ground, cliffs, far houses and Granvale's street as huge pieces that were drawn whole wherever one looked.

## Results

Milliseconds of graphics card time for each frame, lower is better. Measured back to back on a laptop, window 2560x1600, at each map's starting point. Frames per second are 1000 divided by this.

| Map | Quality | Weak card before | after | RTX 5060 before | after |
|---|---|---|---|---|---|
| Valley | Low | 19.1 | 15.1 | | |
| Valley | Medium | 35.1 | 30.2 | | |
| Valley | High | 49.4 | 42.0 | 13.8 | 12.3 |
| Granvale | Low | 24.8 | 19.7 | | |
| Granvale | Medium | 43.0 | 37.7 | | |
| Granvale | High | 54.7 | 46.5 | 13.5 | 11.3 |
| Tarnholm | Low | 17.9 | 16.1 | | |
| Tarnholm | Medium | 33.9 | 32.5 | | |
| Tarnholm | High | 45.4 | 42.6 | 13.7 | 12.7 |

The weak card is the Radeon chip built into the laptop's processor.

## What changed

1. **Mountain shade is a picture** (`shaders/mountain_shade.gdshader`), drawn only when the sun moves, instead of 12 lookups for every corner of the far land and its forests.
2. **Wide things are cut up** (`PaintKit.in_tiles`): the ground, the far ground and Granvale's street and bridge. What is behind the camera is skipped, and lamps draw shadows only of what is beside them. Cliffs come in pieces half as wide.
3. **Cliffs have simpler versions** for far away (`MapCliffs._simplify`), which Godot picks by itself. Before, only models from Blender had them.
4. **Small stones are simple**: `RockForm.pebble` and `rubble` beside `stone`.
5. **Granvale's far houses** are drawn in blocks of 160 m, so each block gets its own simpler version.
6. **Distant grass** beyond 32 m has half the blades, each twice as wide.
7. **The paint effect** looks up 36 points instead of 100 on High.
8. **A computer with only a built-in graphics chip starts on Low** until somebody chooses. Everybody else still starts on High.

## Tried and dropped

- Simpler cliffs for shadows only: even the first step is 15 to 45 cm off, and spots on the rock would shade themselves.
- Handing meshes to the graphics card from several threads: the game waits forever. Only the calculation may be shared out.

## If more speed is needed

- Edge smoothing on High (4x) costs about 10 ms on the weak card and 2x about half of that. This is a matter of taste: thin grass and wires shimmer more.
- On Low, corners cost more than pixels: drawing far fewer pixels takes only 19 to 15 ms. So look for triangles first, above all in shadows.
- Grass is the dearest single thing left on High: about 7 ms of 42 on the weak card.

# Part one: 27 December 2026

The goal: let the game run on weaker PCs without making it look worse.

## Results

Frames per second at the valley's starting point, before and after. Higher is better.

| Quality | Before | After | Gain |
|---|---|---|---|
| Low | 215 | 249 | 16% |
| Medium | 91 | 123 | 35% |
| High | 59 | 92 | 56% |

Measured on a Ryzen 5 3600 with a Radeon RX 5700 XT, at 2560x1440, using Direct3D 12. It has not been tried on a weaker graphics card.

## What changed

### 1. Sun shadows have one fixed softness
- **Before:** shadows grew blurrier the farther they fell from the thing casting them. This was the biggest single cost: about 4.5 of the 15.4 milliseconds each frame took on High when it was measured.
- **Now:** all sun shadows are equally soft. In side-by-side pictures, the painted style hid the difference.
- **Where:** `scenes/atmosphere.tscn`, on the `Sun`: `light_angular_distance` from 0.6 to 0, and `shadow_blur` from 1.3 to 0.9.
- **Careful:** a blur of 2 looked wrong, because shadows came away from the character's feet.

### 2. Distant grass is simpler
- **Before:** every blade of grass was three triangles, however far away.
- **Now:** squares more than about 10 metres away use one triangle per blade, slightly wider at the foot so the grass looks as full.
- **Where:** `scripts/map_kit/map_grass.gd`, setting `PLAIN_FROM`. Grass also thins with distance and ends at `REACH`.
- **Fixed afterward:** the first version made the distant grass by copying the finished nearby patch. That worked in the game, but filled some automatic tests with "Cannot set a buffer on a Multimesh" errors, because those tests run without graphics. The tests still passed, so it was missed at first. Both versions are now planted side by side, one tuft at a time. The grass looks the same, and the errors are gone.

### 3. Grass close to the camera is hidden in a cheaper way
- **Before:** every dot of grass on screen checked whether it was too close to the camera.
- **Now:** each tuft checks once, and folds itself away if it is within 1.5 metres.
- **Where:** `shaders/grass.gdshader`.

### 4. The far forest is split into patches
- **Before:** the whole forest was one object, so all of it was drawn even when only a corner was in view, and again for shadows and reflections.
- **Now:** it is split into squares 130 metres wide, and those out of sight are skipped. The trees stand where they did.
- **Where:** `scripts/map_kit/map_foliage.gd`, setting `FOREST_PATCH`.

Changes 2 to 4 together took High from about 16.9 to 15.4 milliseconds a frame. They were not measured one by one.

## What did not change
Screen resolution, edge smoothing, reflections, the paint effect, amount of grass, and how far shadows reach are the same at every quality level.

## How it was checked
- The smoke test, the map checks and the check for steady light while turning all pass.
- Pictures from before and after were compared at three places in the valley, plus three sunny views comparing only the shadows.

## Known problem: the graphics card sometimes hung
During testing, the RX 5700 XT stopped answering several times. Every crash seen in the tests was on Medium. The cause is not known. Edge smoothing, reflections and changing the quality were each tested and did not explain it.

It has not happened in the tests since these changes, but that does not prove it is fixed. If the game crashes, start it with `Play safely.bat` and keep `safe_log.txt`.

On 30 December 2026 the same card froze twice more, on Low in the safe start (Direct3D 12). Both times the game stopped where the grass changed between detailed and simple tufts, which made it copy plants back from the graphics card and wait. Grass no longer does that: thinning it while walking in the valley went from about 17.7 to 0.7 milliseconds, with exactly the same plants. The card froze again afterward, so grass was only where the freeze was noticed. The cause is still unknown.

## If more speed is needed
Approximate savings on High from what is left. The tool that measured these switched the old, slower shadows back on partway through (since fixed), so measure again before relying on them:

| Idea | Saves per frame | What it would cost |
|---|---|---|
| Less grass | up to 2 ms | Thinner meadows |
| No paint pass | about 2 ms | Loses the painted look and outlines |
| No river reflections | about 1.4 ms | Plainer water |
| Two shadow zones instead of four | about 1.3 ms | Rougher shadows |
| 2x edge smoothing instead of 4x | about 1 ms | Slightly rougher edges |

To measure again, with nothing else running:

```powershell
.\Godot_v4.8-stable_win64_console.exe --path . --rendering-driver d3d12 -s res://tests/cost.gd -- quality=2
```

Use `quality=0` for Low or `quality=1` for Medium. If Godot is in the `Godot` folder, start the command with `.\Godot\` instead.
