# Speed work, 27 December 2026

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

On 30 December 2026 the same card froze twice more, on Low in the safe start (Direct3D 12). Both times the game stopped where the grass changed between detailed and simple tufts, which made it copy plants back from the graphics card and wait. Grass no longer does that: thinning it while walking in the valley went from about 17.7 to 0.7 milliseconds, with exactly the same plants. Whether that was the cause or only the place where a freeze was noticed is not known yet. If it freezes again, see where `safe_log.txt` ends.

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
