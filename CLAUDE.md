# 3D Tabletop

Read `SPEC.md` for the full spec. The owner does not code: explain in plain language with exact clicks.

## Guiding goal (from the owner)
This is a beautiful visual aid for a TTRPG the table runs itself, more than a game. Looks, atmosphere and animation come first; tight controls and game mechanics come second. Movement should be slow and scenic, but not sluggish. Maps should look vast even when the play area is modest.

## Current milestone
**Milestone 1: Walk around.** Steps, each tested by the owner before the next:
1. Moving around: plain valley, stand-in character, third-person camera (built, awaiting owner's test)
2. The valley: play area, midground, backdrop, river, hidden grid data
3. The look: toon shader, outlines, fog, god rays, bloom, look sliders, Low/Medium/High graphics
4. The character: freely licensed animated humanoid (show options and licenses before downloading)

## Commands (PowerShell, from this folder)
- Godot: `.\Godot\Godot_v4.8-stable_win64_console.exe` (not in Git)
- Import after adding files or classes: `<godot> --headless --path . --import`
- Smoke test: `<godot> --headless --path . -s res://tests/smoke_test.gd` (exit code 0 = pass)
- Screenshots to `test_output/`: `<godot> --path . -s res://tests/screenshots.gd`

## Conventions
- Godot 4.8 standard, GDScript with static typing, text file formats only.
- 1 unit = 1 metre. Characters face -Z.
- Matters of taste are `@export` settings with a `##` description, so they show in the Inspector.
- Maps live in `maps/<name>/`; each has a `SpawnPoint` marker.
- Players express intent (`move_direction`, `wants_run`, `request_jump()`) and `Player` acts on it. Keep keyboard reading out of `Player`, so the network can drive it in milestone 2.
- Input actions are defined in `scripts/game_input.gd`.
- Record every outside asset in `ASSETS.md`.
- Commit after each working step with a plain-English message.
